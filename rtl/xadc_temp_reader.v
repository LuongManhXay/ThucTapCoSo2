module xadc_temp_reader #(
    parameter integer EXT_FULLSCALE_MV = 3320 
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        sel_ext_sensor, 
    input  wire        vauxp4,
    input  wire        vauxn4,
    output reg  [15:0] temp_01c        
);
    reg  [6:0]  daddr_in;
    reg         den_in;
    reg  [6:0]  last_daddr;

    wire [15:0] do_out;
    wire        drdy_out;
    wire        eoc_out;
    wire [4:0]  channel_out;

    xadc_wiz_0 u_xadc (
        .daddr_in    (daddr_in),
        .dclk_in     (clk),
        .den_in      (den_in),
        .di_in       (16'h0000),
        .dwe_in      (1'b0),
        .reset_in    (rst),
        .vauxp4      (vauxp4),
        .vauxn4      (vauxn4),
        .vp_in       (1'b0),
        .vn_in       (1'b0),
        .busy_out    (),
        .channel_out (channel_out),
        .do_out      (do_out),
        .drdy_out    (drdy_out),
        .eoc_out     (eoc_out),
        .eos_out     (),
        .alarm_out   ()
    );

    reg [15:0] sum_int, sum_ext;
    reg [3:0]  cnt_int, cnt_ext;
    reg [11:0] avg_int, avg_ext;

    wire [15:0] sum_int_next = sum_int + {4'd0, do_out[15:4]};
    wire [15:0] sum_ext_next = sum_ext + {4'd0, do_out[15:4]};

    wire [31:0] int_scaled = ({20'd0, avg_int} * 32'd5040) >> 12;
    wire [31:0] ext_scaled = ({20'd0, avg_ext} * EXT_FULLSCALE_MV) >> 12;

    reg [15:0] temp_int_01c;
    reg [15:0] temp_ext_01c;

    always @(posedge clk) begin
        if (rst) begin
            daddr_in     <= 7'h00;
            den_in       <= 1'b0;
            last_daddr   <= 7'h00;
            sum_int      <= 16'd0;
            sum_ext      <= 16'd0;
            cnt_int      <= 4'd0;
            cnt_ext      <= 4'd0;
            avg_int      <= 12'd2423; 
            avg_ext      <= 12'd0;
            temp_int_01c <= 16'd250;
            temp_ext_01c <= 16'd0;
            temp_01c     <= 16'd250;
        end else begin
            den_in <= eoc_out;
            if (eoc_out) begin
                daddr_in   <= {2'b00, channel_out};
                last_daddr <= {2'b00, channel_out};
            end

            if (drdy_out) begin
                if (last_daddr == 7'h00) begin
                    if (cnt_int == 4'd15) begin
                        avg_int <= sum_int_next[15:4];
                        sum_int <= 16'd0;
                        cnt_int <= 4'd0;
                    end else begin
                        sum_int <= sum_int_next;
                        cnt_int <= cnt_int + 4'd1;
                    end
                end else if (last_daddr == 7'h14) begin
                    if (cnt_ext == 4'd15) begin
                        avg_ext <= sum_ext_next[15:4];
                        sum_ext <= 16'd0;
                        cnt_ext <= 4'd0;
                    end else begin
                        sum_ext <= sum_ext_next;
                        cnt_ext <= cnt_ext + 4'd1;
                    end
                end
            end

            temp_int_01c <= (int_scaled > 32'd2732) ? (int_scaled[15:0] - 16'd2732) : 16'd0;
            temp_ext_01c <= ext_scaled[15:0];
            temp_01c     <= sel_ext_sensor ? temp_ext_01c : temp_int_01c;
        end
    end
endmodule