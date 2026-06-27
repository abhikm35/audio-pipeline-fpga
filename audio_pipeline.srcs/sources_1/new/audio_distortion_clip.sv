`timescale 1ns / 1ps

module audio_distortion_clip #(
    parameter int SAMPLE_BITS = 24
)(
    input  logic signed [SAMPLE_BITS-1:0] sample_in,

    // Strength control:
    //   00 = light clipping
    //   01 = medium clipping
    //   10 = heavy clipping
    //   11 = extreme clipping
    input  logic [1:0] strength,

    output logic signed [SAMPLE_BITS-1:0] sample_out
);

    logic signed [SAMPLE_BITS-1:0] threshold;

    // ------------------------------------------------------------
    // Threshold selection
    //
    // Lower threshold = more clipping = more distortion.
    //
    // 24-bit signed audio range:
    //   max positive =  24'sh7FFFFF
    //   max negative = -24'sh800000
    // ------------------------------------------------------------
    always_comb begin
        case (strength)
            2'b00: threshold = 24'sh200000;  // light
            2'b01: threshold = 24'sh100000;  // medium
            2'b10: threshold = 24'sh080000;  // heavy
            2'b11: threshold = 24'sh020000;  // extreme
            default: threshold = 24'sh080000;
        endcase
    end

    // ------------------------------------------------------------
    // Clipping distortion
    //
    // If the sample is above +threshold, clamp to +threshold.
    // If the sample is below -threshold, clamp to -threshold.
    // Otherwise, pass the sample through unchanged.
    // ------------------------------------------------------------
    always_comb begin
        if (sample_in > threshold) begin
            sample_out = threshold;
        end
        else if (sample_in < -threshold) begin
            sample_out = -threshold;
        end
        else begin
            sample_out = sample_in;
        end
    end

endmodule