`timescale 1ns / 1ps

module fir_coeff_16tap #(
    parameter int SAMPLE_BITS = 24,
    parameter int COEFF_BITS  = 16,
    parameter int COEFF_FRAC  = 15,
    parameter int NUM_TAPS    = 16
)(
    input  logic clk,
    input  logic rst,

    input  logic sample_valid,

    input  logic signed [SAMPLE_BITS-1:0] sample_in,

    output logic signed [SAMPLE_BITS-1:0] sample_out,
    output logic output_valid
);

    localparam int PRODUCT_BITS = SAMPLE_BITS + COEFF_BITS;
    localparam int ACC_BITS     = PRODUCT_BITS + $clog2(NUM_TAPS);
    localparam int SCALED_BITS  = ACC_BITS - COEFF_FRAC;
    localparam int TAP_BITS     = $clog2(NUM_TAPS);

    // sample_buf[0]  = newest sample x[n]
    // sample_buf[1]  = x[n-1]
    // ...
    // sample_buf[15] = x[n-15]
    logic signed [SAMPLE_BITS-1:0] sample_buf [0:NUM_TAPS-1];

    // Coefficient ROM
    logic signed [COEFF_BITS-1:0] coeff [0:NUM_TAPS-1];

    // Sequential MAC state
    logic busy;
    logic [TAP_BITS-1:0] tap_index;

    logic signed [ACC_BITS-1:0] acc;

    logic signed [PRODUCT_BITS-1:0] product;
    logic signed [ACC_BITS-1:0] product_ext;
    logic signed [ACC_BITS-1:0] acc_next;

    logic signed [SCALED_BITS-1:0] scaled_next;

    logic signed [SCALED_BITS-1:0] max_sample_ext;
    logic signed [SCALED_BITS-1:0] min_sample_ext;

    assign max_sample_ext = {{(SCALED_BITS-SAMPLE_BITS){1'b0}}, 24'sh7FFFFF};
    assign min_sample_ext = {{(SCALED_BITS-SAMPLE_BITS){1'b1}}, 24'sh800000};

    // Current tap multiply
    assign product = sample_buf[tap_index] * coeff[tap_index];

    // Sign-extend product before adding into accumulator
    assign product_ext = {{(ACC_BITS-PRODUCT_BITS){product[PRODUCT_BITS-1]}}, product};

    // Next accumulator value
    assign acc_next = acc + product_ext;

    // Scale after final tap
    assign scaled_next = acc_next >>> COEFF_FRAC;

    // Coefficients from your Python-generated filter
    always_comb begin
        coeff[ 0] = -16'sd189;
        coeff[ 1] = -16'sd177;
        coeff[ 2] = -16'sd27;
        coeff[ 3] =  16'sd626;
        coeff[ 4] =  16'sd1987;
        coeff[ 5] =  16'sd3883;
        coeff[ 6] =  16'sd5764;
        coeff[ 7] =  16'sd6940;
        coeff[ 8] =  16'sd6940;
        coeff[ 9] =  16'sd5764;
        coeff[10] =  16'sd3883;
        coeff[11] =  16'sd1987;
        coeff[12] =  16'sd626;
        coeff[13] = -16'sd27;
        coeff[14] = -16'sd177;
        coeff[15] = -16'sd189;
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            for (int k = 0; k < NUM_TAPS; k = k + 1) begin
                sample_buf[k] <= '0;
            end

            busy         <= 1'b0;
            tap_index    <= '0;
            acc          <= '0;

            sample_out   <= '0;
            output_valid <= 1'b0;
        end
        else begin
            output_valid <= 1'b0;

            // Start a new FIR calculation when a new audio sample arrives.
            //
            // We only start if not busy. This should be fine because the
            // FIR finishes in 16 cycles, and audio samples arrive about
            // every 2048 cycles.
            if (sample_valid && !busy) begin
                // Shift sample history
                for (int k = NUM_TAPS-1; k > 0; k = k - 1) begin
                    sample_buf[k] <= sample_buf[k-1];
                end

                sample_buf[0] <= sample_in;

                // Start MAC operation
                busy      <= 1'b1;
                tap_index <= '0;
                acc       <= '0;
            end

            // Sequential multiply-accumulate.
            //
            // Each clock while busy:
            //   acc += sample_buf[tap_index] * coeff[tap_index]
            else if (busy) begin
                acc <= acc_next;

                if (tap_index == NUM_TAPS-1) begin
                    busy <= 1'b0;

                    // Saturate final scaled result to 24-bit signed audio
                    if (scaled_next > max_sample_ext) begin
                        sample_out <= 24'sh7FFFFF;
                    end
                    else if (scaled_next < min_sample_ext) begin
                        sample_out <= 24'sh800000;
                    end
                    else begin
                        sample_out <= scaled_next[SAMPLE_BITS-1:0];
                    end

                    output_valid <= 1'b1;
                end
                else begin
                    tap_index <= tap_index + 1'b1;
                end
            end
        end
    end

endmodule