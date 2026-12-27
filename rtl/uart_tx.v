module uart_tx #(
    parameter integer CLK_HZ = 100_000_000,
    parameter integer BAUD   = 115_200
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       tx_start,
    input  wire [7:0] tx_data,
    output reg        tx_busy,
    output reg        tx_line
);
    localparam integer BIT_DIV = CLK_HZ / BAUD;

    reg [15:0] baud_cnt;
    reg [3:0]  bit_idx;
    reg [9:0]  shift_reg;

    always @(posedge clk) begin
        if (rst) begin
            tx_busy   <= 1'b0;
            tx_line   <= 1'b1;
            baud_cnt  <= 16'd0;
            bit_idx   <= 4'd0;
            shift_reg <= 10'h3FF;
        end else if (!tx_busy) begin
            tx_line <= 1'b1;
            if (tx_start) begin
                shift_reg <= {1'b1, tx_data, 1'b0};
                tx_busy   <= 1'b1;
                baud_cnt  <= 16'd0;
                bit_idx   <= 4'd0;
            end
        end else begin
            tx_line <= shift_reg[0];
            if (baud_cnt >= BIT_DIV - 1) begin
                baud_cnt  <= 16'd0;
                shift_reg <= {1'b1, shift_reg[9:1]};
                if (bit_idx == 4'd9)
                    tx_busy <= 1'b0;
                else
                    bit_idx <= bit_idx + 4'd1;
            end else begin
                baud_cnt <= baud_cnt + 16'd1;
            end
        end
    end
endmodule