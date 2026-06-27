import tkinter as tk
from tkinter import ttk, messagebox
import serial
import struct
import time
import numpy as np

from matplotlib.figure import Figure
from matplotlib.backends.backend_tkagg import FigureCanvasTkAgg


DEFAULT_PORT = "COM3"
DEFAULT_BAUD = 115200

FS = 48828.125
NUM_TAPS = 64


def make_lowpass(num_taps, fs, cutoff_hz):
    n = np.arange(num_taps)
    mid = (num_taps - 1) / 2
    fc = cutoff_hz / fs

    h = 2 * fc * np.sinc(2 * fc * (n - mid))
    h *= np.hamming(num_taps)

    s = np.sum(h)
    if abs(s) > 1e-12:
        h = h / s

    return h


def make_highpass(num_taps, fs, cutoff_hz):
    lp = make_lowpass(num_taps, fs, cutoff_hz)
    hp = -lp

    mid_index = (num_taps - 1) // 2
    hp[mid_index] += 1.0

    return hp


def make_bandpass(num_taps, fs, low_hz, high_hz):
    lp_high = make_lowpass(num_taps, fs, high_hz)
    lp_low = make_lowpass(num_taps, fs, low_hz)

    bp = lp_high - lp_low

    max_abs = np.max(np.abs(bp))
    if max_abs > 0:
        bp = bp / max_abs * 0.80

    return bp


def make_identity(num_taps):
    h = np.zeros(num_taps)
    h[0] = 1.0
    return h


def make_mute(num_taps):
    return np.zeros(num_taps)


def make_moving_average(num_taps):
    return np.ones(num_taps) / num_taps


def float_to_q15(coeff_float):
    coeff_q15 = np.round(coeff_float * 32768).astype(int)
    coeff_q15 = np.clip(coeff_q15, -32768, 32767)
    return coeff_q15


def q15_to_uart_bytes(coeff_q15):
    data = bytearray()

    for c in coeff_q15:
        data += struct.pack(">h", int(c))

    return data


def frequency_response(coeff_float, fs):
    nfft = 16384

    h_fft = np.fft.rfft(coeff_float, nfft)
    freqs = np.fft.rfftfreq(nfft, d=1 / fs)

    mag = np.abs(h_fft)
    mag_db = 20 * np.log10(mag + 1e-9)

    return freqs, mag_db


class FPGAFilterGUI:
    def __init__(self, root):
        self.root = root
        self.root.title("FPGA UART FIR Filter Designer")
        self.root.geometry("1250x780")
        self.root.minsize(1100, 700)

        self.coeff_float = make_identity(NUM_TAPS)
        self.coeff_q15 = float_to_q15(self.coeff_float)

        self.filter_type = tk.StringVar(value="Low-pass")
        self.single_cut = tk.StringVar(value="1000")
        self.low_cut = tk.StringVar(value="500")
        self.high_cut = tk.StringVar(value="3000")
        self.port = tk.StringVar(value=DEFAULT_PORT)
        self.baud = tk.StringVar(value=str(DEFAULT_BAUD))
        self.status = tk.StringVar(value="Ready")

        self.configure_style()
        self.create_widgets()
        self.update_filter()

    def configure_style(self):
        style = ttk.Style()

        try:
            style.theme_use("clam")
        except tk.TclError:
            pass

        self.root.configure(bg="#15181f")

        style.configure("Main.TFrame", background="#15181f")
        style.configure("Panel.TFrame", background="#20242e")
        style.configure("Header.TLabel", background="#15181f", foreground="#ffffff", font=("Segoe UI", 18, "bold"))
        style.configure("Subheader.TLabel", background="#15181f", foreground="#aeb7c2", font=("Segoe UI", 10))
        style.configure("PanelTitle.TLabel", background="#20242e", foreground="#ffffff", font=("Segoe UI", 11, "bold"))
        style.configure("TLabel", background="#20242e", foreground="#d7dde7", font=("Segoe UI", 10))
        style.configure("TButton", font=("Segoe UI", 10), padding=6)
        style.configure("Send.TButton", font=("Segoe UI", 12, "bold"), padding=10)
        style.configure("TEntry", font=("Segoe UI", 10), padding=4)
        style.configure("TCombobox", font=("Segoe UI", 10), padding=4)
        style.configure("Status.TLabel", background="#11141a", foreground="#9ee493", font=("Segoe UI", 10, "bold"))

    def create_widgets(self):
        main = ttk.Frame(self.root, style="Main.TFrame", padding=14)
        main.pack(fill=tk.BOTH, expand=True)

        header = ttk.Frame(main, style="Main.TFrame")
        header.pack(fill=tk.X, pady=(0, 12))

        ttk.Label(
            header,
            text="FPGA UART FIR Filter Designer",
            style="Header.TLabel"
        ).pack(anchor="w")

        ttk.Label(
            header,
            text=f"Runtime-programmable {NUM_TAPS}-tap Q1.15 FIR filter for Basys 3 audio DSP",
            style="Subheader.TLabel"
        ).pack(anchor="w", pady=(3, 0))

        body = ttk.Frame(main, style="Main.TFrame")
        body.pack(fill=tk.BOTH, expand=True)

        left_panel = ttk.Frame(body, style="Panel.TFrame", padding=14)
        left_panel.pack(side=tk.LEFT, fill=tk.Y, padx=(0, 12))

        right_panel = ttk.Frame(body, style="Panel.TFrame", padding=10)
        right_panel.pack(side=tk.RIGHT, fill=tk.BOTH, expand=True)

        self.create_control_panel(left_panel)
        self.create_plot_panel(right_panel)

        status_bar = ttk.Label(
            main,
            textvariable=self.status,
            style="Status.TLabel",
            anchor="w",
            padding=8
        )
        status_bar.pack(fill=tk.X, pady=(12, 0))

    def create_control_panel(self, parent):
        ttk.Label(parent, text="FPGA Actions", style="PanelTitle.TLabel").pack(anchor="w")

        ttk.Button(
            parent,
            text="Generate / Update Plot",
            command=self.update_filter
        ).pack(fill=tk.X, pady=(10, 6))

        ttk.Button(
            parent,
            text="SEND TO FPGA",
            style="Send.TButton",
            command=self.send_to_fpga
        ).pack(fill=tk.X, pady=(0, 16))

        ttk.Label(parent, text="Filter Controls", style="PanelTitle.TLabel").pack(anchor="w")

        ttk.Label(parent, text="Filter Type").pack(anchor="w", pady=(12, 2))

        filter_box = ttk.Combobox(
            parent,
            textvariable=self.filter_type,
            values=[
                "Identity",
                "Mute",
                "Moving average low-pass",
                "Low-pass",
                "High-pass",
                "Band-pass",
                "Kick drum 40-180 Hz",
                "Voice 300-3500 Hz",
                "Bird reduction low-pass 2500 Hz",
            ],
            state="readonly",
            width=32
        )
        filter_box.pack(fill=tk.X)
        filter_box.bind("<<ComboboxSelected>>", lambda event: self.update_filter())

        ttk.Label(parent, text="Single Cutoff Hz").pack(anchor="w", pady=(10, 2))
        ttk.Entry(parent, textvariable=self.single_cut).pack(fill=tk.X)

        ttk.Label(parent, text="Band-pass Low Hz").pack(anchor="w", pady=(10, 2))
        ttk.Entry(parent, textvariable=self.low_cut).pack(fill=tk.X)

        ttk.Label(parent, text="Band-pass High Hz").pack(anchor="w", pady=(10, 2))
        ttk.Entry(parent, textvariable=self.high_cut).pack(fill=tk.X)

        ttk.Label(parent, text="UART Settings", style="PanelTitle.TLabel").pack(anchor="w", pady=(16, 2))

        ttk.Label(parent, text="COM Port").pack(anchor="w", pady=(8, 2))
        ttk.Entry(parent, textvariable=self.port).pack(fill=tk.X)

        ttk.Label(parent, text="Baud Rate").pack(anchor="w", pady=(8, 2))
        ttk.Entry(parent, textvariable=self.baud).pack(fill=tk.X)

        ttk.Label(parent, text="Quick Presets", style="PanelTitle.TLabel").pack(anchor="w", pady=(16, 4))

        preset_buttons = [
            ("Identity", self.preset_identity),
            ("Mute", self.preset_mute),
            ("Low-pass 1 kHz", self.preset_lowpass_1k),
            ("High-pass 1 kHz", self.preset_highpass_1k),
            ("Band-pass 1-3 kHz", self.preset_bandpass_1k_3k),
            ("Kick 40-180 Hz", self.preset_kick),
            ("Voice 300-3500 Hz", self.preset_voice),
            ("Bird reduction", self.preset_bird),
        ]

        for label, cmd in preset_buttons:
            ttk.Button(parent, text=label, command=cmd).pack(fill=tk.X, pady=2)

        ttk.Label(parent, text="Coefficient Summary", style="PanelTitle.TLabel").pack(anchor="w", pady=(16, 4))

        self.info_text = tk.Text(
            parent,
            width=42,
            height=9,
            bg="#11141a",
            fg="#d7dde7",
            insertbackground="#ffffff",
            relief="flat",
            font=("Consolas", 9)
        )
        self.info_text.pack(fill=tk.BOTH, expand=True)

    def create_plot_panel(self, parent):
        self.fig = Figure(figsize=(8, 6), dpi=100)
        self.fig.patch.set_facecolor("#20242e")

        self.ax_mag = self.fig.add_subplot(211)
        self.ax_coeff = self.fig.add_subplot(212)

        self.canvas = FigureCanvasTkAgg(self.fig, master=parent)
        self.canvas.get_tk_widget().pack(fill=tk.BOTH, expand=True)

    def preset_identity(self):
        self.filter_type.set("Identity")
        self.update_filter()

    def preset_mute(self):
        self.filter_type.set("Mute")
        self.update_filter()

    def preset_lowpass_1k(self):
        self.filter_type.set("Low-pass")
        self.single_cut.set("1000")
        self.update_filter()

    def preset_highpass_1k(self):
        self.filter_type.set("High-pass")
        self.single_cut.set("1000")
        self.update_filter()

    def preset_bandpass_1k_3k(self):
        self.filter_type.set("Band-pass")
        self.low_cut.set("1000")
        self.high_cut.set("3000")
        self.update_filter()

    def preset_kick(self):
        self.filter_type.set("Kick drum 40-180 Hz")
        self.update_filter()

    def preset_voice(self):
        self.filter_type.set("Voice 300-3500 Hz")
        self.update_filter()

    def preset_bird(self):
        self.filter_type.set("Bird reduction low-pass 2500 Hz")
        self.update_filter()

    def get_filter_coeffs(self):
        filter_name = self.filter_type.get()

        if filter_name == "Identity":
            return make_identity(NUM_TAPS)

        if filter_name == "Mute":
            return make_mute(NUM_TAPS)

        if filter_name == "Moving average low-pass":
            return make_moving_average(NUM_TAPS)

        if filter_name == "Low-pass":
            cutoff = float(self.single_cut.get())
            self.validate_cutoff(cutoff)
            return make_lowpass(NUM_TAPS, FS, cutoff)

        if filter_name == "High-pass":
            cutoff = float(self.single_cut.get())
            self.validate_cutoff(cutoff)
            return make_highpass(NUM_TAPS, FS, cutoff)

        if filter_name == "Band-pass":
            low = float(self.low_cut.get())
            high = float(self.high_cut.get())
            self.validate_band(low, high)
            return make_bandpass(NUM_TAPS, FS, low, high)

        if filter_name == "Kick drum 40-180 Hz":
            return make_bandpass(NUM_TAPS, FS, 40, 180)

        if filter_name == "Voice 300-3500 Hz":
            return make_bandpass(NUM_TAPS, FS, 300, 3500)

        if filter_name == "Bird reduction low-pass 2500 Hz":
            return make_lowpass(NUM_TAPS, FS, 2500)

        raise ValueError("Unknown filter type.")

    def validate_cutoff(self, cutoff):
        if cutoff <= 0:
            raise ValueError("Cutoff must be greater than 0 Hz.")

        if cutoff >= FS / 2:
            raise ValueError("Cutoff must be below Nyquist frequency.")

    def validate_band(self, low, high):
        if low <= 0:
            raise ValueError("Low cutoff must be greater than 0 Hz.")

        if high <= low:
            raise ValueError("High cutoff must be greater than low cutoff.")

        if high >= FS / 2:
            raise ValueError("High cutoff must be below Nyquist frequency.")

    def update_filter(self):
        try:
            self.coeff_float = self.get_filter_coeffs()
            self.coeff_q15 = float_to_q15(self.coeff_float)

            self.update_plots()
            self.update_info()

            self.status.set(f"Generated {self.filter_type.get()} filter. Ready to send.")

        except Exception as e:
            self.status.set("Filter generation failed.")
            messagebox.showerror("Filter Error", str(e))

    def update_plots(self):
        freqs, mag_db = frequency_response(self.coeff_float, FS)

        for ax in [self.ax_mag, self.ax_coeff]:
            ax.clear()
            ax.set_facecolor("#15181f")
            ax.tick_params(colors="#d7dde7")
            ax.xaxis.label.set_color("#d7dde7")
            ax.yaxis.label.set_color("#d7dde7")
            ax.title.set_color("#ffffff")
            ax.grid(True, color="#3a4050", alpha=0.55)

            for spine in ax.spines.values():
                spine.set_color("#697386")

        self.ax_mag.plot(freqs, mag_db, linewidth=1.8)
        self.ax_mag.set_title("Magnitude Response")
        self.ax_mag.set_xlabel("Frequency (Hz)")
        self.ax_mag.set_ylabel("Magnitude (dB)")
        self.ax_mag.set_xlim(0, 10000)
        self.ax_mag.set_ylim(-80, 10)

        self.ax_coeff.stem(np.arange(NUM_TAPS), self.coeff_q15)
        self.ax_coeff.set_title("Q1.15 Coefficients Sent to FPGA")
        self.ax_coeff.set_xlabel("Tap Index")
        self.ax_coeff.set_ylabel("Integer Value")

        self.fig.tight_layout()
        self.canvas.draw()

    def update_info(self):
        data = q15_to_uart_bytes(self.coeff_q15)

        self.info_text.delete("1.0", tk.END)

        self.info_text.insert(tk.END, f"Filter: {self.filter_type.get()}\n")
        self.info_text.insert(tk.END, f"Sample Rate: {FS:.3f} Hz\n")
        self.info_text.insert(tk.END, f"NUM_TAPS: {NUM_TAPS}\n")
        self.info_text.insert(tk.END, f"UART Bytes: {len(data)}\n")
        self.info_text.insert(tk.END, f"COM Port: {self.port.get()}\n")
        self.info_text.insert(tk.END, f"Baud: {self.baud.get()}\n\n")

        self.info_text.insert(tk.END, "First 16 Q1.15 coeffs:\n")

        for i, c in enumerate(self.coeff_q15[:16]):
            self.info_text.insert(
                tk.END,
                f"h[{i:02d}] = {int(c):+6d}  0x{int(c) & 0xFFFF:04X}\n"
            )

    def send_to_fpga(self):
        try:
            self.update_filter()

            data = q15_to_uart_bytes(self.coeff_q15)

            port = self.port.get().strip()
            baud = int(self.baud.get())

            self.status.set(f"Sending {len(data)} bytes to FPGA on {port}...")
            self.root.update_idletasks()

            with serial.Serial(port, baud, timeout=1) as ser:
                time.sleep(2)
                ser.write(data)
                ser.flush()

            self.status.set(
                f"Sent {len(data)} bytes to FPGA. Use coefficient FIR mode: SW4 SW3 SW2 = 101."
            )

            messagebox.showinfo(
                "FPGA Load Complete",
                f"Sent {len(data)} bytes to FPGA on {port}.\n\n"
                f"Set switches to coefficient FIR mode:\n"
                f"SW4 SW3 SW2 = 101"
            )

        except Exception as e:
            self.status.set("UART send failed.")
            messagebox.showerror("UART Error", str(e))


if __name__ == "__main__":
    root = tk.Tk()
    app = FPGAFilterGUI(root)
    root.mainloop()