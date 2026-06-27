`timescale 1ns / 1ps

module clock_divider (
    input  logic clk_100mhz,
    input  logic rst,

    output logic mclk,
    output logic bclk,
    output logic lrclk
);

    logic        mclk_count;
    logic [3:0]  bclk_count;
    logic [5:0]  lrclk_count;

    always_ff @(posedge clk_100mhz) begin
        if (rst) begin
            mclk        <= 1'b0;
            bclk        <= 1'b0;
            lrclk       <= 1'b0;

            mclk_count  <= 1'b0;
            bclk_count  <= 4'd0;
            lrclk_count <= 6'd0;
        end else begin

            // ----------------------------------------------------
            // MCLK = 100 MHz / 4 = 25 MHz
            //
            // Toggle every 2 system-clock cycles.
            // Full period = 4 system-clock cycles.
            // ----------------------------------------------------
            if (mclk_count == 1'b1) begin
                mclk_count <= 1'b0;
                mclk <= ~mclk;
            end else begin
                mclk_count <= mclk_count + 1'b1;
            end

            // ----------------------------------------------------
            // BCLK/SCLK = 100 MHz / 32 = 3.125 MHz
            //
            // Toggle every 16 system-clock cycles.
            // Full period = 32 system-clock cycles.
            // ----------------------------------------------------
            if (bclk_count == 4'd15) begin
                bclk_count <= 4'd0;

                // If bclk is currently 0, this toggle creates a rising edge.
                // Count LRCLK only once per full BCLK cycle.
                if (bclk == 1'b0) begin
                    if (lrclk_count == 6'd31) begin
                        lrclk_count <= 6'd0;
                        lrclk <= ~lrclk;
                    end else begin
                        lrclk_count <= lrclk_count + 6'd1;
                    end
                end

                bclk <= ~bclk;
            end else begin
                bclk_count <= bclk_count + 4'd1;
            end
        end
    end

endmodule