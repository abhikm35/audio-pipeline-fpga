`timescale 1ns / 1ps

module fir_coeff_16tap_ram #(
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

    logic signed [SAMPLE_BITS-1:0] delay_line [0:NUM_TAPS-2];
    logic signed [COEFF_BITS-1:0]  coeff_ram  [0:NUM_TAPS-1];

    logic signed [ACC_BITS-1:0]    acc;
    logic signed [SCALED_BITS-1:0] scaled;

    logic signed [SCALED_BITS-1:0] max_sample_ext;
    logic signed [SCALED_BITS-1:0] min_sample_ext;

    assign max_sample_ext = {{(SCALED_BITS-SAMPLE_BITS){1'b0}}, 24'sh7FFFFF};
    assign min_sample_ext = {{(SCALED_BITS-SAMPLE_BITS){1'b1}}, 24'sh800000};

    assign scaled = acc >>> COEFF_FRAC;

    // FIR multiply-accumulate
    always_comb begin
        acc = '0;

        acc = acc + (sample_in * coeff_ram[0]);

        for (int k = 0; k < NUM_TAPS-1; k = k + 1) begin
            acc = acc + (delay_line[k] * coeff_ram[k+1]);
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            for (int k = 0; k < NUM_TAPS-1; k = k + 1) begin
                delay_line[k] <= '0;
            end

            // Default coefficients: 1/16 each in Q1.15
            for (int k = 0; k < NUM_TAPS; k = k + 1) begin
                coeff_ram[k] <= 16'sd2048;
            end

            sample_out   <= '0;
            output_valid <= 1'b0;
        end
        else begin
            output_valid <= 1'b0;

            if (coeff_we) begin
                coeff_ram[coeff_addr] <= coeff_data;
            end

            if (sample_valid) begin
                if (scaled > max_sample_ext) begin
                    sample_out <= 24'sh7FFFFF;
                end
                else if (scaled < min_sample_ext) begin
                    sample_out <= 24'sh800000;
                end
                else begin
                    sample_out <= scaled[SAMPLE_BITS-1:0];
                end

                for (int k = NUM_TAPS-2; k > 0; k = k - 1) begin
                    delay_line[k] <= delay_line[k-1];
                end

                delay_line[0] <= sample_in;

                output_valid <= 1'b1;
            end
        end
    end

endmodule