module pwm_gen #(
    parameter integer CLK_HZ = 100_000_000,
    parameter integer PWM_HZ = 500          
)(
    input  wire       clk,
    input  wire       rst,
    input  wire [9:0] duty_permil,        
    output reg        pwm_out
);
    localparam integer PERIOD_CLKS = CLK_HZ / PWM_HZ;
    localparam [31:0]  PERIOD_U32  = PERIOD_CLKS;

    reg [31:0] cnt;
    reg [31:0] duty_reg;

    wire [31:0] duty_scaled = ({22'd0, duty_permil} * PERIOD_U32) / 32'd1000;
    wire [31:0] duty_next   = (duty_permil >= 10'd1000) ? PERIOD_U32 : duty_scaled;

    always @(posedge clk) begin
        if (rst) begin
            cnt      <= 32'd0;
            duty_reg <= 32'd0;
            pwm_out  <= 1'b0;
        end else begin
            if (cnt >= PERIOD_U32 - 32'd1) begin
                cnt      <= 32'd0;
                duty_reg <= duty_next;
            end else begin
                cnt <= cnt + 32'd1;
            end
            pwm_out <= (cnt < duty_reg);
        end
    end
endmodule