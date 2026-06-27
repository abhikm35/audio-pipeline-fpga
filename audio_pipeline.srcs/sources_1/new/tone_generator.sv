`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06/08/2026 08:27:00 PM
// Design Name: 
// Module Name: tone_generator
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module tone_generator #(
    parameter int SAMPLE_BITS = 24
)(
    input  logic clk,
    input  logic rst,

    // Pulse once per stereo sample frame
    input  logic sample_tick,

    output logic signed [SAMPLE_BITS-1:0] left_sample,
    output logic signed [SAMPLE_BITS-1:0] right_sample
);

    localparam logic signed [SAMPLE_BITS-1:0] AMP_POS = 24'sh080000;
localparam logic signed [SAMPLE_BITS-1:0] AMP_NEG = -24'sh080000;

    logic [5:0] sample_count;
    logic tone_state;

    always_ff @(posedge clk) begin
        if (rst) begin
            sample_count <= 6'd0;
            tone_state   <= 1'b0;
            left_sample  <= '0;
            right_sample <= '0;
        end else begin
            if (sample_tick) begin
                if (sample_count == 6'd47) begin
                    sample_count <= 6'd0;
                    tone_state <= ~tone_state;
                end else begin
                    sample_count <= sample_count + 6'd1;
                end

                if (tone_state) begin
                    left_sample  <= AMP_POS;
                    right_sample <= AMP_POS;
                end else begin
                    left_sample  <= AMP_NEG;
                    right_sample <= AMP_NEG;
                end
            end
        end
    end

endmodule