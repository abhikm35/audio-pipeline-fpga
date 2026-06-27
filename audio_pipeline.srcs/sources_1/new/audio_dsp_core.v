`timescale 1ns / 1ps

module audio_dsp_core #(
    parameter int SAMPLE_BITS = 24,
    parameter int GAIN_BITS   = 16,
    parameter int GAIN_FRAC   = 15
)(
    input  logic clk,
    input  logic rst,

    input  logic sample_valid,

    // sw[4:2] = DSP mode
    // sw[1:0] = DSP parameter / strength
    input  logic [4:0] sw,

    // UART bytes from uart_rx.sv
    input  logic [7:0] uart_rx_data,
    input  logic       uart_rx_valid,

    input  logic signed [SAMPLE_BITS-1:0] left_in,
    input  logic signed [SAMPLE_BITS-1:0] right_in,

    output logic signed [SAMPLE_BITS-1:0] left_out,
    output logic signed [SAMPLE_BITS-1:0] right_out,

    output logic output_valid
);

    // ------------------------------------------------------------
    // Coefficient FIR configuration
    // ------------------------------------------------------------
    localparam int COEFF_FIR_TAPS  = 64;
    localparam int COEFF_BITS      = 16;
    localparam int COEFF_FRAC      = 15;
    localparam int COEFF_ADDR_BITS = $clog2(COEFF_FIR_TAPS);

    // ------------------------------------------------------------
    // Switch decode
    // ------------------------------------------------------------
    logic [2:0] dsp_mode;
    logic [1:0] dsp_param;

    assign dsp_mode  = sw[4:2];
    assign dsp_param = sw[1:0];

    localparam logic [2:0] DSP_BYPASS     = 3'b000;
    localparam logic [2:0] DSP_LOWPASS    = 3'b001;
    localparam logic [2:0] DSP_HIGHPASS   = 3'b010;
    localparam logic [2:0] DSP_DISTORTION = 3'b011;
    localparam logic [2:0] DSP_TREMOLO    = 3'b100;
    localparam logic [2:0] DSP_COEFF_FIR  = 3'b101;

    // ------------------------------------------------------------
    // UART coefficient loader
    //
    // uart_rx.sv gives one byte at a time.
    // uart_coeff_loader combines every 2 bytes into one signed
    // 16-bit coefficient.
    //
    // For 64 taps:
    //   64 coefficients * 2 bytes = 128 UART bytes.
    // ------------------------------------------------------------
    logic coeff_we;
    logic [COEFF_ADDR_BITS-1:0] coeff_addr;
    logic signed [COEFF_BITS-1:0] coeff_data;

    logic coeff_loading;
    logic coeff_load_done;

    uart_coeff_loader #(
        .COEFF_BITS(COEFF_BITS),
        .NUM_TAPS  (COEFF_FIR_TAPS)
    ) u_uart_coeff_loader (
        .clk        (clk),
        .rst        (rst),

        .rx_data    (uart_rx_data),
        .rx_valid   (uart_rx_valid),

        .coeff_we   (coeff_we),
        .coeff_addr (coeff_addr),
        .coeff_data (coeff_data),

        .loading    (coeff_loading),
        .load_done  (coeff_load_done)
    );

    // Do not run the coefficient FIR while new coefficients are loading.
    logic coeff_fir_sample_valid;

    assign coeff_fir_sample_valid = sample_valid && !coeff_loading;

    // ------------------------------------------------------------
    // Moving-average low-pass path
    // ------------------------------------------------------------
    logic signed [SAMPLE_BITS-1:0] left_lowpass;
    logic signed [SAMPLE_BITS-1:0] right_lowpass;

    logic left_lowpass_valid;
    logic right_lowpass_valid;

    fir_lowpass_8tap #(
        .SAMPLE_BITS(SAMPLE_BITS),
        .AVG_SHIFT(6)
    ) u_lowpass_left (
        .clk          (clk),
        .rst          (rst),

        .sample_valid (sample_valid),
        .sample_in    (left_in),

        .sample_out   (left_lowpass),
        .output_valid (left_lowpass_valid)
    );

    fir_lowpass_8tap #(
        .SAMPLE_BITS(SAMPLE_BITS),
        .AVG_SHIFT(6)
    ) u_lowpass_right (
        .clk          (clk),
        .rst          (rst),

        .sample_valid (sample_valid),
        .sample_in    (right_in),

        .sample_out   (right_lowpass),
        .output_valid (right_lowpass_valid)
    );

    // ------------------------------------------------------------
    // High-pass path
    // high_pass = original - low_pass
    // ------------------------------------------------------------
    logic signed [SAMPLE_BITS:0] left_highpass_wide;
    logic signed [SAMPLE_BITS:0] right_highpass_wide;

    always_comb begin
        left_highpass_wide =
            {left_in[SAMPLE_BITS-1], left_in} -
            {left_lowpass[SAMPLE_BITS-1], left_lowpass};

        right_highpass_wide =
            {right_in[SAMPLE_BITS-1], right_in} -
            {right_lowpass[SAMPLE_BITS-1], right_lowpass};
    end

    // ------------------------------------------------------------
    // Distortion path
    // ------------------------------------------------------------
    logic signed [SAMPLE_BITS-1:0] left_distorted;
    logic signed [SAMPLE_BITS-1:0] right_distorted;

    audio_distortion_clip #(
        .SAMPLE_BITS(SAMPLE_BITS)
    ) u_distortion_left (
        .sample_in  (left_in),
        .strength   (dsp_param),
        .sample_out (left_distorted)
    );

    audio_distortion_clip #(
        .SAMPLE_BITS(SAMPLE_BITS)
    ) u_distortion_right (
        .sample_in  (right_in),
        .strength   (dsp_param),
        .sample_out (right_distorted)
    );

    // ------------------------------------------------------------
    // Tremolo path
    // ------------------------------------------------------------
    logic signed [SAMPLE_BITS-1:0] left_tremolo;
    logic signed [SAMPLE_BITS-1:0] right_tremolo;

    logic tremolo_valid;

    audio_tremolo #(
        .SAMPLE_BITS(SAMPLE_BITS)
    ) u_tremolo (
        .clk          (clk),
        .rst          (rst),

        .sample_valid (sample_valid),
        .speed        (dsp_param),

        .left_in      (left_in),
        .right_in     (right_in),

        .left_out     (left_tremolo),
        .right_out    (right_tremolo),

        .output_valid (tremolo_valid)
    );

    // ------------------------------------------------------------
    // Sequential RAM coefficient FIR path
    //
    // Same fir_coeff_16tap_ram_seq module, but now NUM_TAPS = 64.
    // The module name says 16tap, but the parameter makes it 64 taps.
    // ------------------------------------------------------------
    logic signed [SAMPLE_BITS-1:0] left_coeff_fir;
    logic signed [SAMPLE_BITS-1:0] right_coeff_fir;

    logic left_coeff_fir_valid;
    logic right_coeff_fir_valid;

    fir_coeff_16tap_ram_seq #(
        .SAMPLE_BITS (SAMPLE_BITS),
        .COEFF_BITS  (COEFF_BITS),
        .COEFF_FRAC  (COEFF_FRAC),
        .NUM_TAPS    (COEFF_FIR_TAPS)
    ) u_coeff_fir_left (
        .clk          (clk),
        .rst          (rst),

        .sample_valid (coeff_fir_sample_valid),
        .sample_in    (left_in),

        .coeff_we     (coeff_we),
        .coeff_addr   (coeff_addr),
        .coeff_data   (coeff_data),

        .sample_out   (left_coeff_fir),
        .output_valid (left_coeff_fir_valid)
    );

    fir_coeff_16tap_ram_seq #(
        .SAMPLE_BITS (SAMPLE_BITS),
        .COEFF_BITS  (COEFF_BITS),
        .COEFF_FRAC  (COEFF_FRAC),
        .NUM_TAPS    (COEFF_FIR_TAPS)
    ) u_coeff_fir_right (
        .clk          (clk),
        .rst          (rst),

        .sample_valid (coeff_fir_sample_valid),
        .sample_in    (right_in),

        .coeff_we     (coeff_we),
        .coeff_addr   (coeff_addr),
        .coeff_data   (coeff_data),

        .sample_out   (right_coeff_fir),
        .output_valid (right_coeff_fir_valid)
    );

    // ------------------------------------------------------------
    // Final DSP selector
    // ------------------------------------------------------------
    always_ff @(posedge clk) begin
        if (rst) begin
            left_out     <= '0;
            right_out    <= '0;
            output_valid <= 1'b0;
        end
        else begin
            output_valid <= 1'b0;

            if (dsp_mode == DSP_COEFF_FIR) begin

                // While coefficients are actively loading, bypass audio.
                if (coeff_loading) begin
                    if (sample_valid) begin
                        left_out     <= left_in;
                        right_out    <= right_in;
                        output_valid <= 1'b1;
                    end
                end

                // Once not loading, use the sequential coefficient FIR output.
                else begin
                    if (left_coeff_fir_valid && right_coeff_fir_valid) begin
                        left_out     <= left_coeff_fir;
                        right_out    <= right_coeff_fir;
                        output_valid <= 1'b1;
                    end
                end
            end

            else if (sample_valid) begin
                case (dsp_mode)

                    DSP_BYPASS: begin
                        left_out  <= left_in;
                        right_out <= right_in;
                    end

                    DSP_LOWPASS: begin
                        left_out  <= left_lowpass;
                        right_out <= right_lowpass;
                    end

                    DSP_HIGHPASS: begin
                        left_out  <= left_highpass_wide[SAMPLE_BITS-1:0];
                        right_out <= right_highpass_wide[SAMPLE_BITS-1:0];
                    end

                    DSP_DISTORTION: begin
                        left_out  <= left_distorted;
                        right_out <= right_distorted;
                    end

                    DSP_TREMOLO: begin
                        left_out  <= left_tremolo;
                        right_out <= right_tremolo;
                    end

                    default: begin
                        left_out  <= left_in;
                        right_out <= right_in;
                    end

                endcase

                output_valid <= 1'b1;
            end
        end
    end

endmodule