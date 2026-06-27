`timescale 1ns / 1ps

module fir_coeff_16tap_ram_seq #(
    parameter int SAMPLE_BITS = 24,
    parameter int COEFF_BITS  = 16,
    parameter int COEFF_FRAC  = 15,
    parameter int NUM_TAPS    = 16
)(
    input  logic clk,
    input  logic rst,

    input  logic sample_valid,
    input  logic signed [SAMPLE_BITS-1:0] sample_in,

    // Coefficient write interface
    input  logic coeff_we,
    input  logic [$clog2(NUM_TAPS)-1:0] coeff_addr,
    input  logic signed [COEFF_BITS-1:0] coeff_data,

    output logic signed [SAMPLE_BITS-1:0] sample_out,
    output logic output_valid
);

    localparam int PRODUCT_BITS = SAMPLE_BITS + COEFF_BITS;
    localparam int ACC_BITS     = PRODUCT_BITS + $clog2(NUM_TAPS);
    localparam int SCALED_BITS  = ACC_BITS - COEFF_FRAC;
    localparam int TAP_BITS     = $clog2(NUM_TAPS);
    localparam int DEFAULT_COEFF = (1 << COEFF_FRAC) / NUM_TAPS;

    // sample_buf[0]  = newest sample
    // sample_buf[1]  = previous sample
    // ...
    // sample_buf[15] = oldest sample for 16 taps
    logic signed [SAMPLE_BITS-1:0] sample_buf [0:NUM_TAPS-1];

    // Writable coefficient storage
    logic signed [COEFF_BITS-1:0] coeff_ram [0:NUM_TAPS-1];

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

    assign product = sample_buf[tap_index] * coeff_ram[tap_index];

    assign product_ext =
        {{(ACC_BITS-PRODUCT_BITS){product[PRODUCT_BITS-1]}}, product};

    assign acc_next = acc + product_ext;

    assign scaled_next = acc_next >>> COEFF_FRAC;

    always_ff @(posedge clk) begin
        if (rst) begin
            for (int k = 0; k < NUM_TAPS; k = k + 1) begin
                sample_buf[k] <= '0;
            end

            // Default safe coefficients: 1/16 each in Q1.15
            for (int k = 0; k < NUM_TAPS; k = k + 1) begin
                coeff_ram[k] <= COEFF_BITS'(DEFAULT_COEFF);
            end

            busy         <= 1'b0;
            tap_index    <= '0;
            acc          <= '0;

            sample_out   <= '0;
            output_valid <= 1'b0;
        end
        else begin
            output_valid <= 1'b0;

            // Write one coefficient when requested
            if (coeff_we) begin
                coeff_ram[coeff_addr] <= coeff_data;
            end

            // Start FIR calculation when a new audio sample arrives
            if (sample_valid && !busy) begin
                for (int k = NUM_TAPS-1; k > 0; k = k - 1) begin
                    sample_buf[k] <= sample_buf[k-1];
                end

                sample_buf[0] <= sample_in;

                busy      <= 1'b1;
                tap_index <= '0;
                acc       <= '0;
            end

            // Sequential MAC: one tap per clock cycle
            else if (busy) begin
                acc <= acc_next;

                if (tap_index == NUM_TAPS-1) begin
                    busy <= 1'b0;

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