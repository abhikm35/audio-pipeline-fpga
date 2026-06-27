`timescale 1ns / 1ps

module i2s_rx #(
    parameter int SAMPLE_BITS = 24
)(
    input  logic clk,
    input  logic rst,

    input  logic audio_tick,
    input  logic [2:0] phase,
    input  logic [4:0] bit_index,
    input  logic lrclk,

    // Serial data from Pmod ADC
    input  logic sdin,

    // Reconstructed samples
    output logic signed [SAMPLE_BITS-1:0] left_sample,
    output logic signed [SAMPLE_BITS-1:0] right_sample,

    // One-clock valid pulses
    output logic left_valid,
    output logic right_valid
);

    // Synchronize external ADC serial input into clk domain
    logic [2:0] sdin_sync_shift;
    logic sdin_sync;

    assign sdin_sync = sdin_sync_shift[2];

    logic signed [SAMPLE_BITS-1:0] left_shift;
    logic signed [SAMPLE_BITS-1:0] right_shift;

    always_ff @(posedge clk) begin
        if (rst) begin
            sdin_sync_shift <= 3'd0;
        end else begin
            sdin_sync_shift <= {sdin_sync_shift[1:0], sdin};
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            left_shift   <= '0;
            right_shift  <= '0;

            left_sample  <= '0;
            right_sample <= '0;

            left_valid   <= 1'b0;
            right_valid  <= 1'b0;
        end else begin
            left_valid  <= 1'b0;
            right_valid <= 1'b0;

            // Sample ADC data at a controlled phase inside the BCLK period.
            //
            // bit_index 0      = I2S delay bit, ignored
            // bit_index 1-24   = real 24-bit sample bits
            // bit_index 25-31  = padding bits, ignored
            if (audio_tick && phase == 3'd3) begin
                if (bit_index >= 5'd1 && bit_index <= 5'd24) begin

                    if (lrclk == 1'b0) begin
                        left_shift <= {left_shift[SAMPLE_BITS-2:0], sdin_sync};

                        if (bit_index == 5'd24) begin
                            left_sample <= {left_shift[SAMPLE_BITS-2:0], sdin_sync};
                            left_valid  <= 1'b1;
                        end
                    end else begin
                        right_shift <= {right_shift[SAMPLE_BITS-2:0], sdin_sync};

                        if (bit_index == 5'd24) begin
                            right_sample <= {right_shift[SAMPLE_BITS-2:0], sdin_sync};
                            right_valid  <= 1'b1;
                        end
                    end

                end
            end
        end
    end

endmodule