module uart_monitor #(
    parameter integer CLK_HZ = 100_000_000,
    parameter integer BAUD   = 115_200
)(
    input  wire        clk,
    input  wire        rst,
    input  wire [15:0] temp_01c,
    input  wire [15:0] setpoint_01c,
    input  wire [9:0]  duty_permil,
    output wire        uart_tx_pin
);
    localparam integer PRINT_CLKS = CLK_HZ / 2;

    function [15:0] bin2bcd_12;
        input [11:0] bin;
        integer i;
        reg [27:0] sr;
        begin
            sr = {16'd0, bin};
            for (i = 0; i < 12; i = i + 1) begin
                if (sr[15:12] >= 4'd5) sr[15:12] = sr[15:12] + 4'd3;
                if (sr[19:16] >= 4'd5) sr[19:16] = sr[19:16] + 4'd3;
                if (sr[23:20] >= 4'd5) sr[23:20] = sr[23:20] + 4'd3;
                if (sr[27:24] >= 4'd5) sr[27:24] = sr[27:24] + 4'd3;
                sr = sr << 1;
            end
            bin2bcd_12 = sr[27:12];
        end
    endfunction

    wire [25:0] pct_mul = {16'd0, duty_permil} * 26'd6554;
    wire [11:0] pct_int = (duty_permil >= 10'd1000) ? 12'd100 : {5'd0, pct_mul[22:16]};

    reg [31:0] timer;
    reg [1:0]  state;
    reg [4:0]  char_idx;
    reg [15:0] t_bcd, sp_bcd, pct_bcd;
    reg        tx_start;
    reg [7:0]  tx_data;
    wire       tx_busy;

    localparam S_IDLE = 2'd0, S_LOAD = 2'd1, S_WAIT_ACK = 2'd2, S_WAIT_DONE = 2'd3;

    uart_tx #(.CLK_HZ(CLK_HZ), .BAUD(BAUD)) u_tx (
        .clk      (clk),
        .rst      (rst),
        .tx_start (tx_start),
        .tx_data  (tx_data),
        .tx_busy  (tx_busy),
        .tx_line  (uart_tx_pin)
    );

    reg [7:0] curr_char;
    always @(*) begin
        case (char_idx)
            5'd0:  curr_char = 8'h54; 
            5'd1:  curr_char = 8'h3D; 
            5'd2:  curr_char = {4'h3, t_bcd[15:12]};
            5'd3:  curr_char = {4'h3, t_bcd[11:8]};
            5'd4:  curr_char = {4'h3, t_bcd[7:4]};
            5'd5:  curr_char = 8'h2E; 
            5'd6:  curr_char = {4'h3, t_bcd[3:0]};
            5'd7:  curr_char = 8'h43; 
            5'd8:  curr_char = 8'h20;
            5'd9:  curr_char = 8'h53; 
            5'd10: curr_char = 8'h3D; 
            5'd11: curr_char = {4'h3, sp_bcd[11:8]};
            5'd12: curr_char = {4'h3, sp_bcd[7:4]};
            5'd13: curr_char = 8'h2E; 
            5'd14: curr_char = {4'h3, sp_bcd[3:0]};
            5'd15: curr_char = 8'h43; 
            5'd16: curr_char = 8'h20;
            5'd17: curr_char = 8'h44; 
            5'd18: curr_char = 8'h3D; 
            5'd19: curr_char = {4'h3, pct_bcd[11:8]};
            5'd20: curr_char = {4'h3, pct_bcd[7:4]};
            5'd21: curr_char = {4'h3, pct_bcd[3:0]};
            5'd22: curr_char = 8'h25; 
            5'd23: curr_char = 8'h0D;
            default: curr_char = 8'h0A;
        endcase
    end

    always @(posedge clk) begin
        if (rst) begin
            timer    <= 32'd0;
            state    <= S_IDLE;
            char_idx <= 5'd0;
            t_bcd    <= 16'd0;
            sp_bcd   <= 16'd0;
            pct_bcd  <= 16'd0;
            tx_start <= 1'b0;
            tx_data  <= 8'd0;
        end else begin
            tx_start <= 1'b0;
            timer    <= (timer >= PRINT_CLKS - 1) ? 32'd0 : (timer + 32'd1);

            case (state)
                S_IDLE: begin
                    if (timer == 32'd0) begin
                        t_bcd    <= bin2bcd_12(temp_01c[11:0]);
                        sp_bcd   <= bin2bcd_12(setpoint_01c[11:0]);
                        pct_bcd  <= bin2bcd_12(pct_int);
                        char_idx <= 5'd0;
                        state    <= S_LOAD;
                    end
                end
                S_LOAD: begin
                    tx_data  <= curr_char;
                    tx_start <= 1'b1;
                    state    <= S_WAIT_ACK;
                end
                S_WAIT_ACK: begin
                    if (tx_busy) state <= S_WAIT_DONE;
                end
                S_WAIT_DONE: begin
                    if (!tx_busy) begin
                        if (char_idx == 5'd24)
                            state <= S_IDLE;
                        else begin
                            char_idx <= char_idx + 5'd1;
                            state    <= S_LOAD;
                        end
                    end
                end
            endcase
        end
    end
endmodule