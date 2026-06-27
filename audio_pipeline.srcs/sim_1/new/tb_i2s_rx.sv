`timescale 1ns / 1ps

module tb_i2s_rx;

    localparam int SAMPLE_BITS = 24;
    localparam int SLOT_BITS   = 32;

    logic bclk;
    logic rst;
    logic lrclk;
    logic sdin;

    logic signed [SAMPLE_BITS-1:0] left_sample;
    logic signed [SAMPLE_BITS-1:0] right_sample;

    logic left_valid;
    logic right_valid;

    i2s_rx #(
        .SAMPLE_BITS(SAMPLE_BITS),
        .SLOT_BITS(SLOT_BITS)
    ) dut (
        .bclk(bclk),
        .rst(rst),
        .lrclk(lrclk),
        .sdin(sdin),

        .left_sample(left_sample),
        .right_sample(right_sample),

        .left_valid(left_valid),
        .right_valid(right_valid)
    );

    // Fake BCLK: 3.125 MHz, period = 320 ns
    initial begin
        bclk = 1'b0;
        forever #160 bclk = ~bclk;
    end

    // ------------------------------------------------------------
    // Drive one I2S channel slot into sdin
    //
    // Slot format:
    //   1 delay bit
    //   24 sample bits, MSB first
    //   7 padding bits
    //
    // Total = 32 BCLK cycles
    // ------------------------------------------------------------
    task automatic send_i2s_slot(
        input logic [SAMPLE_BITS-1:0] sample
    );
        int i;
        begin
            // I2S delay bit
            @(negedge bclk);
            sdin = 1'b0;

            // 24 sample bits, MSB first
            for (i = SAMPLE_BITS-1; i >= 0; i--) begin
                @(negedge bclk);
                sdin = sample[i];
            end

            // 7 padding zeros
            for (i = 0; i < SLOT_BITS - SAMPLE_BITS - 1; i++) begin
                @(negedge bclk);
                sdin = 1'b0;
            end
        end
    endtask

    // ------------------------------------------------------------
    // Main test
    // ------------------------------------------------------------
    initial begin
        logic [23:0] expected_right;
        logic [23:0] expected_left;

        rst   = 1'b1;
        lrclk = 1'b0;
        sdin  = 1'b0;

        expected_right = 24'hABCDEF;
        expected_left  = 24'h123456;

        repeat (5) @(posedge bclk);
        rst = 1'b0;

        $display("Reset released");

        // ========================================================
        // Send/check RIGHT channel
        // ========================================================
        @(negedge bclk);
        lrclk = 1'b1;

        $display("Sending RIGHT sample: 0x%06h", expected_right);

        fork
            begin
                send_i2s_slot(expected_right);
            end

            begin
                wait (right_valid == 1'b1);
                #1;

                if (right_sample !== expected_right) begin
                    $error("RIGHT mismatch. Expected 0x%06h, got 0x%06h",
                           expected_right, right_sample);
                end else begin
                    $display("RIGHT passed. Got 0x%06h", right_sample);
                end
            end
        join

        // ========================================================
        // Send/check LEFT channel
        // ========================================================
        @(negedge bclk);
        lrclk = 1'b0;

        $display("Sending LEFT sample: 0x%06h", expected_left);

        fork
            begin
                send_i2s_slot(expected_left);
            end

            begin
                wait (left_valid == 1'b1);
                #1;

                if (left_sample !== expected_left) begin
                    $error("LEFT mismatch. Expected 0x%06h, got 0x%06h",
                           expected_left, left_sample);
                end else begin
                    $display("LEFT passed. Got 0x%06h", left_sample);
                end
            end
        join

        $display("I2S RX test completed");
        $finish;
    end

endmodule