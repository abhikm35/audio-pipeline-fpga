`timescale 1ns / 1ps

module mute_gain_control #(
    parameter int SAMPLE_WIDTH = 24
)(
    // Lower switches control the setting
    input  logic [3:0]                     param,

    input  logic signed [SAMPLE_WIDTH-1:0] left_in,
    input  logic signed [SAMPLE_WIDTH-1:0] right_in,

    output logic signed [SAMPLE_WIDTH-1:0] left_out,
    output logic signed [SAMPLE_WIDTH-1:0] right_out
);

    always_comb begin
        case (param)

            4'd0: begin
                // Full mute
                left_out  = '0;
                right_out = '0;
            end

            4'd1: begin
                // Very quiet, divide by 8
                left_out  = left_in  >>> 3;
                right_out = right_in >>> 3;
            end

            4'd2: begin
                // Half volume, divide by 2
                left_out  = left_in  >>> 1;
                right_out = right_in >>> 1;
            end

            4'd3: begin
                // Normal volume
                left_out  = left_in;
                right_out = right_in;
            end

            default: begin
                // Default to normal volume
                left_out  = left_in;
                right_out = right_in;
            end

        endcase
    end

endmodule