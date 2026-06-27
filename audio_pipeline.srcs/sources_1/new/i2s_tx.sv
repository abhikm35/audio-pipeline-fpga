`timescale 1ns / 1ps

module i2s_tx #(
    parameter int SAMPLE_BITS = 24
)(
    input  logic clk,
    input  logic rst,

    input  logic audio_tick,
    input  logic [2:0] phase,
    input  logic [4:0] bit_index,
    input  logic lrclk,

    input  logic signed [SAMPLE_BITS-1:0] left_sample,
    input  logic signed [SAMPLE_BITS-1:0] right_sample,

    output logic sdout
);

    logic signed [SAMPLE_BITS-1:0] left_shift;
    logic signed [SAMPLE_BITS-1:0] right_shift;

    always_ff @(posedge clk) begin
        if (rst) begin
            left_shift  <= '0;
            right_shift <= '0;
        end
        else begin

            // Load fresh samples during the I2S delay bit.
            // This prepares the shift registers before bit_index 1.
            if (audio_tick && phase == 3'd7 && bit_index == 5'd0) begin
                left_shift  <= left_sample;
                right_shift <= right_sample;
            end

            // Shift after each active data bit.
            // Audio data is transmitted during bit_index 1 through 24.
            else if (audio_tick && phase == 3'd7 &&
                     bit_index >= 5'd1 && bit_index <= 5'd24) begin

                if (lrclk == 1'b0) begin
                    left_shift <= {left_shift[SAMPLE_BITS-2:0], 1'b0};
                end
                else begin
                    right_shift <= {right_shift[SAMPLE_BITS-2:0], 1'b0};
                end
            end
        end
    end

    // Drive current MSB during active sample bits.
    // Drive 0 during delay/padding bits.
    always_comb begin
        if (bit_index >= 5'd1 && bit_index <= 5'd24) begin
            if (lrclk == 1'b0) begin
                sdout = left_shift[SAMPLE_BITS-1];
            end
            else begin
                sdout = right_shift[SAMPLE_BITS-1];
            end
        end
        else begin
            sdout = 1'b0;
        end
    end

endmodule