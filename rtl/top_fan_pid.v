module top_fan_pid #(
    parameter integer CLK_HZ = 100_000_000
)(
    input  wire       CLK100MHZ,
    input  wire [0:0] btn,          
    input  wire [3:0] sw,           
    input  wire       vaux4_p,
    input  wire       vaux4_n,
    output wire [3:0] led,          
    output wire [0:0] ja,           
    output wire       uart_rxd_out  
);
    reg [1:0] rst_sync;
    reg [3:0] sw_s1, sw_s2;

    always @(posedge CLK100MHZ) begin
        rst_sync <= {rst_sync[0], btn[0]};
        sw_s1    <= sw;
        sw_s2    <= sw_s1;
    end
    wire rst = rst_sync[1];

    reg [15:0] setpoint_01c;
    always @(*) begin
        case (sw_s2[2:0])
            3'b000: setpoint_01c = 16'd250; 
            3'b001: setpoint_01c = 16'd280; 
            3'b010: setpoint_01c = 16'd300; 
            3'b011: setpoint_01c = 16'd320; 
            3'b100: setpoint_01c = 16'd350; 
            3'b101: setpoint_01c = 16'd400; 
            3'b110: setpoint_01c = 16'd450; 
            3'b111: setpoint_01c = 16'd500; 
        endcase
    end

    wire [15:0] temp_01c;
    wire [9:0]  duty_permil;

    xadc_temp_reader #(.EXT_FULLSCALE_MV(3320)) u_temp (
        .clk            (CLK100MHZ),
        .rst            (rst),
        .sel_ext_sensor (sw_s2[3]),
        .vauxp4         (vaux4_p),
        .vauxn4         (vaux4_n),
        .temp_01c       (temp_01c)
    );

    pid_controller #(
        .SAMPLE_CLKS (CLK_HZ / 10),
        .KP_Q4       (16'sd80),
        .KI_Q4       (16'sd2),
        .KD_Q4       (16'sd40),
        .MIN_DUTY    (10'd250)     
    ) u_pid (
        .clk          (CLK100MHZ),
        .rst          (rst),
        .temp_01c     (temp_01c),
        .setpoint_01c (setpoint_01c),
        .duty_permil  (duty_permil)
    );

    pwm_gen #(
        .CLK_HZ (CLK_HZ),
        .PWM_HZ (500)               
    ) u_pwm (
        .clk         (CLK100MHZ),
        .rst         (rst),
        .duty_permil (duty_permil),
        .pwm_out     (ja[0])
    );

    uart_monitor #(
        .CLK_HZ (CLK_HZ),
        .BAUD   (115_200)
    ) u_uart (
        .clk          (CLK100MHZ),
        .rst          (rst),
        .temp_01c     (temp_01c),
        .setpoint_01c (setpoint_01c),
        .duty_permil  (duty_permil),
        .uart_tx_pin  (uart_rxd_out)
    );

    assign led[0] = (duty_permil > 10'd0);
    assign led[1] = (duty_permil >= 10'd250);
    assign led[2] = (duty_permil >= 10'd500);
    assign led[3] = (duty_permil >= 10'd750);
endmodule