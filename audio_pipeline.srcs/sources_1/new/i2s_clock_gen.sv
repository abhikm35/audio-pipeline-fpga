`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06/10/2026 01:08:24 PM
// Design Name: 
// Module Name: i2s_clock_gen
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

`timescale 1ns / 1ps

module i2s_clock_gen (
    input  logic clk_100mhz,
    input  logic rst,

    output logic mclk,
    output logic bclk,
    output logic lrclk,

    // One-cycle pulse on clk_100mhz every MCLK tick
    output logic audio_tick,

    // I2S frame position
    output logic [2:0] phase,
    output logic [4:0] bit_index
);

    // 100 MHz / 4 = 25 MHz MCLK
    logic [1:0] mclk_div;

    // 512 MCLK ticks per stereo frame
    //
    // 8 MCLK ticks per BCLK bit
    // 32 BCLK bits per channel
    // 2 channels per stereo frame
    //
    // 8 * 32 * 2 = 512
    logic [8:0] frame_count;

    always_ff @(posedge clk_100mhz) begin
        if (rst) begin
            mclk_div    <= 2'd0;
            frame_count <= 9'd0;
            audio_tick  <= 1'b0;
        end else begin
            audio_tick <= 1'b0;

            mclk_div <= mclk_div + 2'd1;

            // Advance the I2S frame timing once per MCLK period
            if (mclk_div == 2'd3) begin
                frame_count <= frame_count + 9'd1;
                audio_tick  <= 1'b1;
            end
        end
    end

    // MCLK = 25 MHz
    assign mclk = mclk_div[1];

    // BCLK = MCLK / 8 = 3.125 MHz
    assign bclk = frame_count[2];

    // LRCLK = MCLK / 512 = 48.828 kHz
    assign lrclk = frame_count[8];

    // Frame decomposition:
    //
    // frame_count[8]   = channel select
    // frame_count[7:3] = bit index inside 32-bit channel slot
    // frame_count[2:0] = phase inside one BCLK bit period
    assign phase     = frame_count[2:0];
    assign bit_index = frame_count[7:3];

endmodule