module pid_controller #(
    parameter integer SAMPLE_CLKS = 10_000_000, 
    parameter signed [15:0] KP_Q4 = 16'sd80,     
    parameter signed [15:0] KI_Q4 = 16'sd2,     
    parameter signed [15:0] KD_Q4 = 16'sd40,      
    parameter [9:0] MIN_DUTY      = 10'd250       
)(
    input  wire        clk,
    input  wire        rst,
    input  wire [15:0] temp_01c,
    input  wire [15:0] setpoint_01c,
    output reg  [9:0]  duty_permil   
);
    localparam signed [33:0] I_MAX_Q4   = 34'sd16000;
    localparam signed [33:0] I_MIN_Q4   = 34'sd0;
    localparam signed [34:0] MAX_DUTY_S = 35'sd1000;
    localparam signed [34:0] MIN_DUTY_S = {25'd0, MIN_DUTY};

    reg [31:0] sample_cnt;
    wire sample_tick = (sample_cnt >= SAMPLE_CLKS - 1);

    always @(posedge clk) begin
        if (rst)
            sample_cnt <= 32'd0;
        else if (sample_tick)
            sample_cnt <= 32'd0;
        else
            sample_cnt <= sample_cnt + 32'd1;
    end

    wire signed [16:0] err_now = $signed({1'b0, temp_01c}) - $signed({1'b0, setpoint_01c});

    reg signed [16:0] prev_err, err_r, d_err_r;
    reg               first_sample;
    reg               tick_d1, tick_d2;

    reg signed [32:0] p_term_r, i_step_r, d_term_r;
    reg               err_pos_r;
    reg signed [33:0] i_acc;

    wire signed [34:0] pid_sum_q4 = $signed(p_term_r) + $signed(i_acc) + $signed(d_term_r);
    wire signed [34:0] pid_out    = pid_sum_q4 >>> 4;
    wire signed [33:0] i_next     = i_acc + $signed({i_step_r[32], i_step_r});

    always @(posedge clk) begin
        if (rst) begin
            prev_err     <= 17'sd0;
            err_r        <= 17'sd0;
            d_err_r      <= 17'sd0;
            first_sample <= 1'b1;
            tick_d1      <= 1'b0;
            tick_d2      <= 1'b0;
            p_term_r     <= 33'sd0;
            i_step_r     <= 33'sd0;
            d_term_r     <= 33'sd0;
            err_pos_r    <= 1'b0;
            i_acc        <= 34'sd0;
            duty_permil  <= 10'd0;
        end else begin
            tick_d1 <= 1'b0;
            tick_d2 <= 1'b0;

            if (sample_tick) begin
                err_r        <= err_now;
                d_err_r      <= first_sample ? 17'sd0 : (err_now - prev_err);
                prev_err     <= err_now;
                first_sample <= 1'b0;
                tick_d1      <= 1'b1;
            end

            if (tick_d1) begin
                p_term_r  <= KP_Q4 * err_r;
                i_step_r  <= KI_Q4 * err_r;
                d_term_r  <= KD_Q4 * d_err_r;
                err_pos_r <= (err_r > 17'sd0);
                tick_d2   <= 1'b1;
            end

            if (tick_d2) begin
                if (!(pid_out >= MAX_DUTY_S && err_pos_r)) begin
                    if (i_next > I_MAX_Q4)
                        i_acc <= I_MAX_Q4;
                    else if (i_next < I_MIN_Q4)
                        i_acc <= I_MIN_Q4;
                    else
                        i_acc <= i_next;
                end

                if (pid_out <= 35'sd0)
                    duty_permil <= 10'd0;
                else if (pid_out >= MAX_DUTY_S)
                    duty_permil <= 10'd1000;
                else if (pid_out < MIN_DUTY_S)
                    duty_permil <= MIN_DUTY;
                else
                    duty_permil <= pid_out[9:0];
            end
        end
    end
endmodule