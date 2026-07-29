# FPGA Audio DSP Pipeline

A real-time stereo audio-effects pipeline for the Digilent Basys 3 and Pmod I2S2. The FPGA receives 24-bit I2S audio from the Pmod ADC, applies a switch-selected effect, and sends the processed audio to the Pmod DAC. A 64-tap FIR filter can also be designed on a host computer and loaded at runtime over UART.

## Features

- Stereo, 24-bit I2S input and output
- Approximately 48.828 kHz sample rate
- Bypass, moving-average low-pass, high-pass, distortion, and tremolo modes
- Runtime-programmable 64-tap FIR filter with signed Q1.15 coefficients
- Python GUI for filter design, frequency-response preview, and UART transfer
- UART signals exposed to a Vivado Integrated Logic Analyzer (ILA)

## System overview

```text
 Audio source
      |
      v
 Pmod I2S2 ADC --> I2S receiver --> DSP core --> I2S transmitter --> Pmod I2S2 DAC
                                      ^
                                      |
                         Basys 3 switches (mode/strength)
                                      ^
                                      |
 PC filter GUI --> USB-UART --> coefficient loader --> 64-tap FIR coefficient RAM
```

The design derives all audio clocks from the Basys 3's 100 MHz clock:

- MCLK: 25 MHz
- BCLK: 3.125 MHz
- LRCLK/sample rate: 48.828125 kHz
- I2S format: 32-bit slots containing 24-bit signed samples

## Hardware and software requirements

### Hardware

- Digilent Basys 3 (`xc7a35tcpg236-1`)
- Digilent Pmod I2S2 connected to the JA header
- Audio input source and output device
- USB cable for FPGA programming and UART communication

### Software

- AMD/Xilinx Vivado 2025.2 (the project may also open in a compatible newer release)
- Python 3
- Python packages: `numpy`, `matplotlib`, and `pyserial`
- Tkinter, normally included with Python on Windows and available as a system package on Linux

Install the Python packages with:

```bash
python -m pip install numpy matplotlib pyserial
```

On Debian/Ubuntu, install Tkinter if it is missing:

```bash
sudo apt install python3-tk
```

## Build and program the FPGA

1. Clone the repository and enter it:

   ```bash
   git clone https://github.com/abhikm35/audio-pipeline-fpga.git
   cd audio-pipeline-fpga
   ```

2. Open `audio_pipeline.xpr` in Vivado:

   ```bash
   vivado audio_pipeline.xpr
   ```

3. In Vivado, run **Synthesis**, **Implementation**, and **Generate Bitstream**.
4. Connect the Basys 3, open **Hardware Manager**, and program the device.
5. Press the center button (`btnC`) to reset the design when needed.

The top-level module is `top_lvl`, and the pin assignments are in
`audio_pipeline.srcs/constrs_1/new/audio_pipeline.xdc`.

## Pmod I2S2 connection

Connect the Pmod I2S2 to the Basys 3 JA header. The design uses both rows of the connector:

| JA pin | Pmod I2S2 signal |
| --- | --- |
| JA1 | DAC MCLK |
| JA2 | DAC LRCK |
| JA3 | DAC SCLK/BCLK |
| JA4 | DAC SDIN |
| JA7 | ADC MCLK |
| JA8 | ADC LRCK |
| JA9 | ADC SCLK/BCLK |
| JA10 | ADC SDOUT |

## Selecting an audio effect

Switches `SW4:SW2` select the effect. `SW1:SW0` control the selected effect where applicable.

| `SW4:SW2` | Effect | `SW1:SW0` |
| --- | --- | --- |
| `000` | Bypass | Not used |
| `001` | 64-sample moving-average low-pass | Not used |
| `010` | High-pass (`input - low-pass`) | Not used |
| `011` | Hard-clipping distortion | `00` light, `01` medium, `10` heavy, `11` extreme |
| `100` | Square-wave tremolo | `00` slow, `01` medium, `10` fast, `11` very fast |
| `101` | UART-programmable 64-tap FIR | Not used |
| `110`, `111` | Bypass | Not used |

## Loading a custom FIR filter

The host sends exactly 64 signed Q1.15 coefficients over the Basys 3 USB-UART connection. Each coefficient is encoded as a signed 16-bit, big-endian value, for a total transfer of 128 bytes at 115200 baud.

### Filter designer GUI

Start the GUI:

```bash
python fpga_filter_gui.py
```

Then:

1. Select a filter type or preset.
2. Set the cutoff frequencies when applicable.
3. Enter the Basys 3 serial port and leave the baud rate at `115200`.
4. Select **Generate / Update Plot** to inspect the response.
5. Select **SEND TO FPGA**.
6. Set `SW4:SW2` to `101` to hear the programmable FIR output.

The default port is `COM3`. Change it in the GUI to the port used by your board, such as `COM4` on Windows or `/dev/ttyUSB0` on Linux.

### Command-line example

`send_uart_test.py` generates and sends a 64-tap low-pass filter. Before running it, edit `PORT` and `CUTOFF_HZ` near the top of the script:

```bash
python send_uart_test.py
```

Audio is temporarily bypassed while a new coefficient set is being loaded. The UART protocol has no header, acknowledgement, or checksum, so reset the board and resend all 128 bytes if a transfer is interrupted.

## Repository layout

```text
audio-pipeline-fpga/
├── audio_pipeline.xpr
├── audio_pipeline.srcs/
│   ├── constrs_1/new/audio_pipeline.xdc
│   ├── sim_1/new/                  # Vivado testbenches
│   └── sources_1/new/              # I2S, UART, DSP, and effect RTL
├── fpga_filter_gui.py
└── send_uart_test.py
```

Important RTL modules:

- `top_lvl.sv`: top-level hardware integration
- `i2s_clock_gen.sv`: MCLK, BCLK, LRCLK, and frame timing
- `i2s_rx.sv` / `i2s_tx.sv`: 24-bit stereo I2S interfaces
- `audio_dsp_core.v`: effect selection and stereo processing
- `uart_rx.sv` / `uart_coeff_loader.sv`: coefficient receive path
- `fir_coeff_16tap_ram_seq.sv`: parameterized sequential FIR, configured for 64 taps

Some module names retain their original tap counts, but the active design overrides their parameters to use 64 taps.

## Simulation status

Vivado is configured to use XSim with `tb_i2s_rx` as the simulation top. The included I2S testbenches target an earlier I2S module interface and may need to be updated before they compile against the current RTL. There is not yet an automated system-level testbench or CI flow.

## Current limitations

- FIR coefficient transfers are receive-only and provide no acknowledgement or integrity check.
- Generated bitstreams are not committed; build the project locally in Vivado.
- The repository contains several earlier RTL variants that are not instantiated by `top_lvl`.
- The fixed low-pass, high-pass, and programmable FIR modes do not use `SW1:SW0`.

