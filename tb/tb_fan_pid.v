`timescale 1ns / 1ps

module tb_fan_pid;
    reg         clk = 1'b0;
    reg         rst = 1'b1;
    reg  [15:0] setpoint_01c = 16'd300; 
    reg  signed [15:0] temp_q4 = 16'sd4000; 
    wire [15:0] temp_01c = (temp_q4 > 0) ? temp_q4[15:4] : 16'd0;

    wire [9:0]  duty_permil;
    wire        pwm_out;

    always #5 clk = ~clk;

    pid_controller #(
        .SAMPLE_CLKS (4000),
        .KP_Q4       (16'sd80),
        .KI_Q4       (16'sd2),
        .KD_Q4       (16'sd40),
        .MIN_DUTY    (10'd250)
    ) dut_pid (
        .clk          (clk),
        .rst          (rst),
        .temp_01c     (temp_01c),
        .setpoint_01c (setpoint_01c),
        .duty_permil  (duty_permil)
    );

    pwm_gen #(
        .CLK_HZ (100_000_000),
        .PWM_HZ (500)
    ) dut_pwm (
        .clk         (clk),
        .rst         (rst),
        .duty_permil (duty_permil),
        .pwm_out     (pwm_out)
    );

    always @(posedge clk) begin
        if (rst)
            temp_q4 <= 16'sd4000;
        else if (dut_pid.sample_tick)
            temp_q4 <= temp_q4 + 16'sd16 - $signed({11'd0, duty_permil[9:5]});
    end

    initial begin
        #100;
        rst = 1'b0;
        #20_000_000; 
        $finish;
    end
endmodule