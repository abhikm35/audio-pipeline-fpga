`timescale 1ns / 1ps

module audio_dsp_gain #(
    parameter int SAMPLE_BITS = 24,
    parameter int GAIN_BITS   = 16,
    parameter int GAIN_FRAC   = 15
)(
    input  logic clk,
    input  logic rst,

    input  logic sample_valid,

    // Still only using 2 switches for now
    input  logic [1:0] sw,

    input  logic signed [SAMPLE_BITS-1:0] left_in,
    input  logic signed [SAMPLE_BITS-1:0] right_in,

    output logic signed [SAMPLE_BITS-1:0] left_out,
    output logic signed [SAMPLE_BITS-1:0] right_out,

    output logic output_valid
);

    // ------------------------------------------------------------
    // Low-pass path
    // ------------------------------------------------------------
    logic signed [SAMPLE_BITS-1:0] left_lowpass;
    logic signed [SAMPLE_BITS-1:0] right_lowpass;

    logic left_lowpass_valid;
    logic right_lowpass_valid;

    fir_lowpass_moving_avg #(
        .SAMPLE_BITS(SAMPLE_BITS),
        .AVG_SHIFT(6)
    ) u_lowpass_left (
        .clk(clk),
        .rst(rst),

        .sample_valid(sample_valid),

        .sample_in(left_in),

        .sample_out(left_lowpass),
        .output_valid(left_lowpass_valid)
    );

    fir_lowpass_moving_avg #(
        .SAMPLE_BITS(SAMPLE_BITS),
        .AVG_SHIFT(6)
    ) u_lowpass_right (
        .clk(clk),
        .rst(rst),

        .sample_valid(sample_valid),

        .sample_in(right_in),

        .sample_out(right_lowpass),
        .output_valid(right_lowpass_valid)
    );

    // ------------------------------------------------------------
    // High-pass path
    //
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
        .strength   (2'b10),          // fixed heavy distortion for now
        .sample_out (left_distorted)
    );

    audio_distortion_clip #(
        .SAMPLE_BITS(SAMPLE_BITS)
    ) u_distortion_right (
        .sample_in  (right_in),
        .strength   (2'b10),          // fixed heavy distortion for now
        .sample_out (right_distorted)
    );

    // ------------------------------------------------------------
    // Final DSP selector
    //
    // sw[1:0]:
    //   00 = bypass
    //   01 = low-pass FIR
    //   10 = high-pass FIR
    //   11 = distortion/clipping
    // ------------------------------------------------------------
    always_ff @(posedge clk) begin
        if (rst) begin
            left_out     <= '0;
            right_out    <= '0;
            output_valid <= 1'b0;
        end
        else begin
            output_valid <= 1'b0;

            if (sample_valid) begin
                case (sw[1:0])

                    2'b00: begin
                        // Bypass
                        left_out  <= left_in;
                        right_out <= right_in;
                    end

                    2'b01: begin
                        // Low-pass FIR
                        left_out  <= left_lowpass;
                        right_out <= right_lowpass;
                    end

                    2'b10: begin
                        // High-pass FIR
                        left_out  <= left_highpass_wide[SAMPLE_BITS-1:0];
                        right_out <= right_highpass_wide[SAMPLE_BITS-1:0];
                    end

                    2'b11: begin
                        // Distortion
                        left_out  <= left_distorted;
                        right_out <= right_distorted;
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