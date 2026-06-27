`timescale 1ns / 1ps

module top_lvl (
    input  logic clk,
    input  logic btnC,

    // Basys 3 switches for DSP control
    //
    // sw[4:2] = DSP mode
    // sw[1:0] = DSP parameter / strength
    input  logic [4:0] sw,

    // UART receive from PC through Basys 3 USB-UART bridge
    input  logic uart_rx,

    // DAC side of Pmod I2S2
    output logic pmod_dac_mclk,
    output logic pmod_dac_bclk,
    output logic pmod_dac_lrclk,
    output logic pmod_dac_sdin,

    // ADC side of Pmod I2S2
    output logic pmod_adc_mclk,
    output logic pmod_adc_bclk,
    output logic pmod_adc_lrclk,
    input  logic pmod_adc_sdout
);

    // ------------------------------------------------------------
    // I2S timing signals
    // ------------------------------------------------------------
    logic mclk;
    logic bclk;
    logic lrclk;

    logic audio_tick;
    logic [2:0] phase;
    logic [4:0] bit_index;

    // ------------------------------------------------------------
    // UART debug signals
    //
    // These are the only signals marked for ILA right now.
    // ------------------------------------------------------------
    (* mark_debug = "true" *) logic [7:0] uart_rx_data;
    (* mark_debug = "true" *) logic       uart_rx_valid;
    (* mark_debug = "true" *) logic       uart_rx_dbg;

    assign uart_rx_dbg = uart_rx;

    uart_rx #(
        .CLK_FREQ_HZ(100_000_000),
        .BAUD_RATE  (115200)
    ) u_uart_rx (
        .clk      (clk),
        .rst      (btnC),

        .uart_rx  (uart_rx),

        .rx_data  (uart_rx_data),
        .rx_valid (uart_rx_valid)
    );

    // ------------------------------------------------------------
    // Debug copies of serial pins
    // Kept as normal signals, not ILA probes.
    // ------------------------------------------------------------
    logic adc_sdout_dbg;
    logic dac_sdin_dbg;

    always_ff @(posedge clk) begin
        if (btnC) begin
            adc_sdout_dbg <= 1'b0;
            dac_sdin_dbg  <= 1'b0;
        end
        else begin
            adc_sdout_dbg <= pmod_adc_sdout;
            dac_sdin_dbg  <= pmod_dac_sdin;
        end
    end

    // ------------------------------------------------------------
    // Samples from RX
    // ------------------------------------------------------------
    logic signed [23:0] left_in;
    logic signed [23:0] right_in;

    logic left_valid;
    logic right_valid;

    // ------------------------------------------------------------
    // Samples after DSP
    // ------------------------------------------------------------
    logic signed [23:0] left_processed;
    logic signed [23:0] right_processed;

    // ------------------------------------------------------------
    // DSP control
    // ------------------------------------------------------------
    logic sample_valid;
    logic dsp_valid;

    // Use right_valid so the DSP updates once per full stereo frame.
    assign sample_valid = right_valid;

    // ------------------------------------------------------------
    // Clock / timing generator
    // ------------------------------------------------------------
    i2s_clock_gen u_i2s_clock_gen (
        .clk_100mhz(clk),
        .rst(btnC),

        .mclk(mclk),
        .bclk(bclk),
        .lrclk(lrclk),

        .audio_tick(audio_tick),
        .phase(phase),
        .bit_index(bit_index)
    );

    // ------------------------------------------------------------
    // I2S RX
    // ------------------------------------------------------------
    i2s_rx u_i2s_rx_phase (
        .clk(clk),
        .rst(btnC),

        .audio_tick(audio_tick),
        .phase(phase),
        .bit_index(bit_index),
        .lrclk(lrclk),

        .sdin(pmod_adc_sdout),

        .left_sample(left_in),
        .right_sample(right_in),

        .left_valid(left_valid),
        .right_valid(right_valid)
    );

    // ------------------------------------------------------------
    // Audio DSP Core
    //
    // sw[4:2]:
    //   000 = bypass
    //   001 = moving-average low-pass
    //   010 = high-pass
    //   011 = distortion
    //   100 = tremolo
    //   101 = coefficient FIR
    //
    // sw[1:0]:
    //   parameter / strength inside selected effect
    // ------------------------------------------------------------
    audio_dsp_core #(
        .SAMPLE_BITS(24),
        .GAIN_BITS(16),
        .GAIN_FRAC(15)
    ) u_audio_dsp_core (
        .clk(clk),
        .rst(btnC),

        .sample_valid(sample_valid),

        .sw(sw),

        .uart_rx_data(uart_rx_data),
        .uart_rx_valid(uart_rx_valid),

        .left_in(left_in),
        .right_in(right_in),

        .left_out(left_processed),
        .right_out(right_processed),

        .output_valid(dsp_valid)
    );

    // ------------------------------------------------------------
    // I2S TX
    // ------------------------------------------------------------
    i2s_tx u_i2s_tx_phase (
        .clk(clk),
        .rst(btnC),

        .audio_tick(audio_tick),
        .phase(phase),
        .bit_index(bit_index),
        .lrclk(lrclk),

        .left_sample(left_processed),
        .right_sample(right_processed),

        .sdout(pmod_dac_sdin)
    );

    // ------------------------------------------------------------
    // Send generated clocks to both sides of Pmod I2S2
    // ------------------------------------------------------------
    assign pmod_dac_mclk  = mclk;
    assign pmod_dac_bclk  = bclk;
    assign pmod_dac_lrclk = lrclk;

    assign pmod_adc_mclk  = mclk;
    assign pmod_adc_bclk  = bclk;
    assign pmod_adc_lrclk = lrclk;

endmodule