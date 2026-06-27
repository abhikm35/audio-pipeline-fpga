`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06/08/2026 03:29:26 PM
// Design Name: 
// Module Name: tb_clock_divider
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

module tb_clock_divider;

    logic clk_100mhz;
    logic rst;

    logic mclk;
    logic bclk;
    logic lrclk;

    clock_divider dut (
        .clk_100mhz(clk_100mhz),
        .rst(rst),
        .mclk(mclk),
        .bclk(bclk),
        .lrclk(lrclk)
    );

    // 100 MHz clock = 10 ns period
    initial begin
        clk_100mhz = 1'b0;
        forever #5 clk_100mhz = ~clk_100mhz;
    end

    initial begin
        rst = 1'b1;
        #100;
        rst = 1'b0;

        // Run long enough to see LRCLK toggle multiple times
        #200000;

        $finish;
    end

endmodule
