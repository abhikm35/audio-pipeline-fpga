`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06/08/2026 08:16:24 PM
// Design Name: 
// Module Name: tb_i2s_tx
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


`timescale 1ns/1ps

module tb_i2s_tx;

    localparam int SAMPLE_BITS = 24;
    localparam int SLOT_BITS   = 32;

    logic bclk;
    logic rst;
    logic lrclk;
    logic sdout;

    logic signed [SAMPLE_BITS-1:0] left_sample;
    logic signed [SAMPLE_BITS-1:0] right_sample;

    // DUT
    i2s_tx #(
        .SAMPLE_BITS(SAMPLE_BITS),
        .SLOT_BITS(SLOT_BITS)
    ) dut (
        .bclk(bclk),
        .rst(rst),
        .lrclk(lrclk),
        .left_sample(left_sample),
        .right_sample(right_sample),
        .sdout(sdout)
    );

    // ------------------------------------------------------------
    // Generate fake BCLK
    // BCLK period = 320 ns
    // Frequency = 3.125 MHz
    // ------------------------------------------------------------
    initial begin
        bclk = 1'b0;
        forever #160 bclk = ~bclk;
    end

    // ------------------------------------------------------------
    // Generate fake LRCLK
    // LRCLK low  for 32 BCLK cycles
    // LRCLK high for 32 BCLK cycles
    // ------------------------------------------------------------
    initial begin
        lrclk = 1'b0;

        forever begin
            repeat (SLOT_BITS) @(posedge bclk);
            lrclk = ~lrclk;
        end
    end

    // ------------------------------------------------------------
    // Task to check one I2S channel slot
    //
    // Expected behavior after LRCLK changes:
    //   BCLK 1: delay bit, should be 0
    //   BCLK 2-25: 24 sample bits, MSB first
    //   BCLK 26-32: padding zeros
    // ------------------------------------------------------------
    task automatic check_channel(
        input string channel_name,
        input logic [SAMPLE_BITS-1:0] expected_sample
    );
        int i;

        begin
            // Wait one BCLK after LRCLK transition.
            // This is the I2S delay bit.
            @(posedge bclk);
            #1;

            if (sdout !== 1'b0) begin
                $error("[%s] I2S delay bit incorrect. Expected 0, got %b",
                       channel_name, sdout);
            end else begin
                $display("[%s] Delay bit passed", channel_name);
            end

            // Check the 24 sample bits, MSB first.
            for (i = SAMPLE_BITS-1; i >= 0; i--) begin
                @(posedge bclk);
                #1;

                if (sdout !== expected_sample[i]) begin
                    $error("[%s] Sample bit mismatch at bit %0d. Expected %b, got %b",
                           channel_name, i, expected_sample[i], sdout);
                end
            end

            $display("[%s] 24 sample bits passed: 0x%06h",
                     channel_name, expected_sample);

            // Check padding zeros.
            // We already used:
            //   1 delay bit + 24 sample bits = 25 BCLK cycles
            // For a 32-bit slot, remaining padding = 7 cycles.
            for (i = 0; i < SLOT_BITS - SAMPLE_BITS - 1; i++) begin
                @(posedge bclk);
                #1;

                if (sdout !== 1'b0) begin
                    $error("[%s] Padding bit mismatch. Expected 0, got %b",
                           channel_name, sdout);
                end
            end

            $display("[%s] Padding bits passed", channel_name);
        end
    endtask

    // ------------------------------------------------------------
    // Main test
    // ------------------------------------------------------------
    initial begin
        rst = 1'b1;

        left_sample  = 24'h123456;
        right_sample = 24'hABCDEF;

        // Hold reset for a few BCLK cycles
        repeat (4) @(posedge bclk);
        rst = 1'b0;

        $display("Reset released");

        // Wait for a clean LRCLK transition to right channel.
        @(posedge lrclk);
        $display("Checking right channel");
        check_channel("RIGHT", right_sample);

        // Wait for LRCLK transition back to left channel.
        @(negedge lrclk);
        $display("Checking left channel");
        check_channel("LEFT", left_sample);

        // Try another set of samples.
        left_sample  = 24'h000001;
        right_sample = 24'h800000;

        @(posedge lrclk);
        $display("Checking right channel with new sample");
        check_channel("RIGHT", right_sample);

        @(negedge lrclk);
        $display("Checking left channel with new sample");
        check_channel("LEFT", left_sample);

        $display("I2S TX test completed");
        $finish;
    end

endmodule