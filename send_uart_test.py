import serial
import time
import struct
import numpy as np

PORT = "COM3"
BAUD = 115200

FS = 48828.125
NUM_TAPS = 64

# Bird-chirp reduction:
# Lower cutoff = stronger bird reduction, but more muffled audio.
# Try 3000, 2500, 1800.
CUTOFF_HZ = 2500

def make_lowpass(num_taps, fs, cutoff_hz):
    n = np.arange(num_taps)
    mid = (num_taps - 1) / 2

    fc = cutoff_hz / fs

    # Ideal low-pass impulse response
    h = 2 * fc * np.sinc(2 * fc * (n - mid))

    # Window to reduce ringing
    window = np.hamming(num_taps)
    h = h * window

    # Normalize DC gain to 1.0
    h = h / np.sum(h)

    return h

coeff_float = make_lowpass(NUM_TAPS, FS, CUTOFF_HZ)

# Convert floating-point coefficients to signed Q1.15
coeff_q15 = np.round(coeff_float * 32768).astype(int)
coeff_q15 = np.clip(coeff_q15, -32768, 32767)

print("64-tap low-pass filter for reducing bird chirps")
print(f"Cutoff frequency: {CUTOFF_HZ} Hz")
print("Number of coefficients:", len(coeff_q15))

print("\nQ1.15 coefficients:")
for i, c in enumerate(coeff_q15):
    print(f"h[{i:2d}] = {int(c):+6d}   hex = 0x{int(c) & 0xFFFF:04X}")

data = bytearray()

for c in coeff_q15:
    # signed 16-bit, big-endian: high byte first, low byte second
    data += struct.pack(">h", int(c))

print("\nTotal bytes to send:", len(data))
print("Bytes:")
print([hex(b) for b in data])

with serial.Serial(PORT, BAUD, timeout=1) as ser:
    time.sleep(2)
    ser.write(data)
    ser.flush()

print("Done. Sent 64-tap bird-reduction low-pass coefficients.")