`timescale 1ns / 1ps

module fir_lowpass_8tap #(
    parameter int SAMPLE_BITS = 24,

    // AVG_SHIFT = 6 means 2^6 = 64-sample moving average.
    //
    // For different strengths:
    //   AVG_SHIFT = 3 -> 8 samples, mild
    //   AVG_SHIFT = 4 -> 16 samples
    //   AVG_SHIFT = 5 -> 32 samples
    //   AVG_SHIFT = 6 -> 64 samples, stronger
    //   AVG_SHIFT = 7 -> 128 samples, very muffled
    parameter int AVG_SHIFT = 6
)(
    input  logic clk,
    input  logic rst,

    input  logic sample_valid,

    input  logic signed [SAMPLE_BITS-1:0] sample_in,

    output logic signed [SAMPLE_BITS-1:0] sample_out,
    output logic output_valid
);

    localparam int NUM_TAPS     = 1 << AVG_SHIFT;
    localparam int PREV_SAMPLES = NUM_TAPS - 1;
    localparam int SUM_BITS     = SAMPLE_BITS + AVG_SHIFT;

    // Stores previous samples.
    // sample_in is the current sample.
    // history[0] is x[n-1]
    // history[1] is x[n-2]
    // ...
    logic signed [SAMPLE_BITS-1:0] history [0:PREV_SAMPLES-1];

    logic signed [SUM_BITS-1:0] sum;

    integer i;

    // Sum current sample + previous NUM_TAPS-1 samples
    always_comb begin
        sum = {{AVG_SHIFT{sample_in[SAMPLE_BITS-1]}}, sample_in};

        for (i = 0; i < PREV_SAMPLES; i = i + 1) begin
            sum = sum + {{AVG_SHIFT{history[i][SAMPLE_BITS-1]}}, history[i]};
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < PREV_SAMPLES; i = i + 1) begin
                history[i] <= '0;
            end

            sample_out   <= '0;
            output_valid <= 1'b0;
        end
        else begin
            output_valid <= 1'b0;

            if (sample_valid) begin
                // Divide by NUM_TAPS.
                // Since NUM_TAPS is power of 2, this is just arithmetic shift.
                sample_out <= sum >>> AVG_SHIFT;

                // Shift sample history
                for (i = PREV_SAMPLES-1; i > 0; i = i - 1) begin
                    history[i] <= history[i-1];
                end

                history[0] <= sample_in;

                output_valid <= 1'b1;
            end
        end
    end

endmodule