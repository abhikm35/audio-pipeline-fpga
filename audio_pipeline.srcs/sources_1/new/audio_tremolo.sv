`timescale 1ns / 1ps

module audio_tremolo #(
    parameter int SAMPLE_BITS = 24
)(
    input  logic clk,
    input  logic rst,

    // One pulse per new stereo audio frame
    input  logic sample_valid,

    // Speed control:
    //   00 = slow
    //   01 = medium
    //   10 = fast
    //   11 = very fast
    input  logic [1:0] speed,

    input  logic signed [SAMPLE_BITS-1:0] left_in,
    input  logic signed [SAMPLE_BITS-1:0] right_in,

    output logic signed [SAMPLE_BITS-1:0] left_out,
    output logic signed [SAMPLE_BITS-1:0] right_out,

    output logic output_valid
);

    // Counts audio samples, not 100 MHz clock cycles
    logic [15:0] sample_count;

    // 0 = loud section
    // 1 = quiet section
    logic tremolo_state;

    logic [15:0] toggle_period;

    // ------------------------------------------------------------
    // Choose tremolo speed
    //
    // Your sample rate is about 48.8 kHz.
    //
    // toggle_period controls how long each loud/quiet section lasts.
    // Smaller period = faster tremolo.
    // ------------------------------------------------------------
    always_comb begin
        case (speed)
            2'b00: toggle_period = 16'd12000; // slow
            2'b01: toggle_period = 16'd6000;  // medium
            2'b10: toggle_period = 16'd3000;  // fast
            2'b11: toggle_period = 16'd1500;  // very fast
            default: toggle_period = 16'd6000;
        endcase
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            sample_count  <= 16'd0;
            tremolo_state <= 1'b0;

            left_out      <= '0;
            right_out     <= '0;
            output_valid  <= 1'b0;
        end
        else begin
            output_valid <= 1'b0;

            if (sample_valid) begin
                // ------------------------------------------------
                // Update tremolo state
                // ------------------------------------------------
                if (sample_count >= toggle_period) begin
                    sample_count  <= 16'd0;
                    tremolo_state <= ~tremolo_state;
                end
                else begin
                    sample_count <= sample_count + 16'd1;
                end

                // ------------------------------------------------
                // Apply tremolo
                //
                // tremolo_state = 0: full volume
                // tremolo_state = 1: quiet volume
                // ------------------------------------------------
                if (tremolo_state == 1'b0) begin
                    left_out  <= left_in;
                    right_out <= right_in;
                end
                else begin
                    // Quiet section: divide by 4
                    left_out  <= left_in  >>> 2;
                    right_out <= right_in >>> 2;
                end

                output_valid <= 1'b1;
            end
        end
    end

endmodule