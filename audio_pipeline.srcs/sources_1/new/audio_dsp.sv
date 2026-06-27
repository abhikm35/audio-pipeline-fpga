`timescale 1ns / 1ps

module audio_dsp #(
    parameter int SAMPLE_BITS = 24
)(
    input  logic signed [SAMPLE_BITS-1:0] left_in,
    input  logic signed [SAMPLE_BITS-1:0] right_in,

    output logic signed [SAMPLE_BITS-1:0] left_out,
    output logic signed [SAMPLE_BITS-1:0] right_out
);

    // Reduced-gain passthrough for bring-up
    assign left_out  = left_in;
    assign right_out = right_in;

endmodule