`timescale 1ns / 1ps

module uart_coeff_loader #(
    parameter int COEFF_BITS = 16,
    parameter int NUM_TAPS   = 16
)(
    input  logic clk,
    input  logic rst,

    // From uart_rx.sv
    input  logic [7:0] rx_data,
    input  logic       rx_valid,

    // To fir_coeff_16tap_ram_seq
    output logic coeff_we,
    output logic [$clog2(NUM_TAPS)-1:0] coeff_addr,
    output logic signed [COEFF_BITS-1:0] coeff_data,

    // Status
    output logic loading,
    output logic load_done
);

    localparam int ADDR_BITS = $clog2(NUM_TAPS);

    typedef enum logic [0:0] {
        S_WAIT_HIGH,
        S_WAIT_LOW
    } state_t;

    state_t state;

    logic [7:0] high_byte;
    logic [ADDR_BITS-1:0] tap_index;

    always_ff @(posedge clk) begin
        if (rst) begin
            state      <= S_WAIT_HIGH;

            high_byte  <= 8'd0;
            tap_index  <= '0;

            coeff_we   <= 1'b0;
            coeff_addr <= '0;
            coeff_data <= '0;

            loading    <= 1'b0;
            load_done  <= 1'b0;
        end
        else begin
            coeff_we  <= 1'b0;
            load_done <= 1'b0;

            case (state)

                S_WAIT_HIGH: begin
                    if (rx_valid) begin
                        high_byte <= rx_data;
                        loading   <= 1'b1;
                        state     <= S_WAIT_LOW;
                    end
                end

                S_WAIT_LOW: begin
                    if (rx_valid) begin
                        coeff_we   <= 1'b1;
                        coeff_addr <= tap_index;
                        coeff_data <= signed'({high_byte, rx_data});

                        if (tap_index == NUM_TAPS-1) begin
                            tap_index <= '0;
                            loading   <= 1'b0;
                            load_done <= 1'b1;
                            state     <= S_WAIT_HIGH;
                        end
                        else begin
                            tap_index <= tap_index + 1'b1;
                            state     <= S_WAIT_HIGH;
                        end
                    end
                end

                default: begin
                    state <= S_WAIT_HIGH;
                end

            endcase
        end
    end

endmodule