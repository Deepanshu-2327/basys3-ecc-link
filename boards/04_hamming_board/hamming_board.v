`timescale 1ns / 1ps

module basys3_wrapper (
    input  wire        clk,
    input  wire [15:0] sw,
    output wire [15:0] led,
    output wire [6:0]  seg,
    output wire [3:0]  an
);

    reg  [7:0] reg_A = 8'd0;
    reg  [7:0] reg_B = 8'd0;

    wire [7:0] next_A;
    wire [7:0] next_B;

    bit8_mux2to1 mux_A (
        .in0(sw[7:0]),
        .in1(reg_A),
        .select(sw[8]),
        .out(next_A)
    );

    bit8_mux2to1 mux_B (
        .in0(reg_B),
        .in1(sw[7:0]),
        .select(sw[8]),
        .out(next_B)
    );

    always @(posedge clk) begin
        reg_A <= next_A;
        reg_B <= next_B;
    end

    wire [7:0] diff_vector;
    wire [3:0] dist_val;
    wire       eq_flag;
    wire       within_flag;

    hamming_distance8 core (
        .A(reg_A),
        .B(reg_B),
        .threshold(sw[12:9]),
        .difference(diff_vector),
        .distance(dist_val),
        .equal(eq_flag),
        .within_threshold(within_flag)
    );

    assign led[7:0]  = diff_vector;
    assign led[13:8] = 6'b000000;
    assign led[14]   = within_flag;
    assign led[15]   = eq_flag;

    display_controller disp (
        .clk(clk),
        .distance(dist_val),
        .seg(seg),
        .an(an)
    );

endmodule

module bit8_mux2to1(
    input  wire [7:0] in0,
    input  wire [7:0] in1,
    input  wire select,
    output wire [7:0] out
);

    wire select_not;
    assign select_not = ~select;


  assign out = ({8{select_not}} & in0) | ({8{select}} & in1);

endmodule

module display_controller (
    input  wire clk,
    input  wire [3:0] distance,
    output wire [6:0] seg,
    output reg  [3:0] an
);
    reg [19:0] cnt = 0;
    reg [3:0]  digit;

    always @(posedge clk) begin
        cnt <= cnt + 1;
    end

    always @(*) begin
        case (cnt[19:18])
            2'b00: begin
                an = 4'b1110;
                digit = distance;
            end
            2'b01: begin
                an = 4'b1101;
                digit = 4'd0;
            end
            2'b10: begin
                an = 4'b1011;
                digit = 4'd10;
            end
            2'b11: begin
                an = 4'b0111;
                digit = 4'd10;
            end
        endcase
    end

    seven_seg_decoder dec (
        .num(digit),
        .seg(seg)
    );

endmodule

module seven_seg_decoder (
    input  wire [3:0] num,
    output reg [6:0] seg
);

    always @(*) begin
        case (num)
            4'd0:    seg = 7'b1000000;
            4'd1:    seg = 7'b1111001;
            4'd2:    seg = 7'b0100100;
            4'd3:    seg = 7'b0110000;
            4'd4:    seg = 7'b0011001;
            4'd5:    seg = 7'b0010010;
            4'd6:    seg = 7'b0000010;
            4'd7:    seg = 7'b1111000;
            4'd8:    seg = 7'b0000000;
            4'd9:    seg = 7'b0010000;
            4'd10:   seg = 7'b0111111; // just middle on
            default: seg = 7'b1111111;
        endcase
    end
endmodule
