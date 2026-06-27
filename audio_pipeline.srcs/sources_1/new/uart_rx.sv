`timescale 1ns / 1ps

module uart_rx #(
    parameter int CLK_FREQ_HZ = 100_000_000,
    parameter int BAUD_RATE   = 115200
)(
    input  logic clk,
    input  logic rst,

    // Serial UART input from PC / USB-UART bridge
    input  logic uart_rx,

    // Received byte
    output logic [7:0] rx_data,

    // One-clock pulse when rx_data is valid
    output logic rx_valid
);

    localparam int CLKS_PER_BIT = CLK_FREQ_HZ / BAUD_RATE;
    localparam int HALF_BIT     = CLKS_PER_BIT / 2;

    typedef enum logic [2:0] {
        S_IDLE,
        S_START,
        S_DATA,
        S_STOP,
        S_DONE
    } state_t;

    state_t state;

    logic [$clog2(CLKS_PER_BIT)-1:0] clk_count;
    logic [2:0] bit_index;
    logic [7:0] rx_shift;

    // Two-flop synchronizer for async UART input
    logic uart_rx_sync_0;
    logic uart_rx_sync_1;

    always_ff @(posedge clk) begin
        if (rst) begin
            uart_rx_sync_0 <= 1'b1;
            uart_rx_sync_1 <= 1'b1;
        end
        else begin
            uart_rx_sync_0 <= uart_rx;
            uart_rx_sync_1 <= uart_rx_sync_0;
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            state     <= S_IDLE;
            clk_count <= '0;
            bit_index <= '0;
            rx_shift  <= '0;
            rx_data   <= '0;
            rx_valid  <= 1'b0;
        end
        else begin
            rx_valid <= 1'b0;

            case (state)

                S_IDLE: begin
                    clk_count <= '0;
                    bit_index <= '0;

                    // UART line is normally high.
                    // A low level means start bit detected.
                    if (uart_rx_sync_1 == 1'b0) begin
                        state <= S_START;
                    end
                end

                S_START: begin
                    // Wait to the middle of the start bit.
                    if (clk_count == HALF_BIT - 1) begin
                        clk_count <= '0;

                        // Confirm start bit is still low.
                        if (uart_rx_sync_1 == 1'b0) begin
                            state <= S_DATA;
                        end
                        else begin
                            state <= S_IDLE;
                        end
                    end
                    else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                S_DATA: begin
                    // Sample each data bit once per UART bit period.
                    if (clk_count == CLKS_PER_BIT - 1) begin
                        clk_count <= '0;

                        // UART sends least-significant bit first.
                        rx_shift[bit_index] <= uart_rx_sync_1;

                        if (bit_index == 3'd7) begin
                            bit_index <= '0;
                            state     <= S_STOP;
                        end
                        else begin
                            bit_index <= bit_index + 1'b1;
                        end
                    end
                    else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                S_STOP: begin
                    // Wait through the stop bit.
                    if (clk_count == CLKS_PER_BIT - 1) begin
                        clk_count <= '0;
                        state     <= S_DONE;
                    end
                    else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                S_DONE: begin
                    rx_data  <= rx_shift;
                    rx_valid <= 1'b1;
                    state    <= S_IDLE;
                end

                default: begin
                    state <= S_IDLE;
                end

            endcase
        end
    end

endmodule