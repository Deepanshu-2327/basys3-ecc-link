`timescale 1ns / 1ps

module wrapper (
    input wire clk,
    input wire [11:0] sw,
    output wire [11:0] led,
    output wire [6:0] seg,
    output wire [3:0] an
);


    wire [3:0] data_in = sw[3:0];
    wire [7:0] error_mask = sw[11:4];


    wire [7:0] codeword;
    wire [7:0] received;
    wire [7:0] corrected_codeword;
    wire [3:0] data_out;
    wire [2:0] syndrome;
    wire [3:0] error_weight;
    wire no_error;
    wire single_error_corrected;
    wire double_error_detected;
    wire data_valid;

    secded_system core (data_in,error_mask,codeword,received,corrected_codeword,data_out,syndrome,error_weight,no_error,single_error_corrected,double_error_detected,data_valid);

    assign led[7:0] = corrected_codeword;
    assign led[8] = no_error;
    assign led[9] = single_error_corrected;
    assign led[10] = double_error_detected;
    assign led[11] = data_valid;

    display_controller display(clk,data_in,data_out,syndrome,error_weight,data_valid,seg,an);


endmodule

module display_controller (
    input wire clk,
    input wire [3:0] data_in,
    input wire [3:0] data_out,
    input wire [2:0] syndrome,
    input wire [3:0] error_weight,
    input wire data_valid,
    output wire [6:0] seg,
    output reg [3:0] an
);
    reg [19:0] cnt = 20'd0;
    reg [4:0] digit_code;

    always @(posedge clk) begin
        cnt <= cnt + 1'b1;
    end

    // moving through digits
    always @(*) begin
        case (cnt[19:18])
            2'b00: begin
                an = 4'b1110;
                digit_code = {1'b0, error_weight}; //padding with zeros
            end
            2'b01: begin
                an = 4'b1101;
                digit_code = {2'b00, syndrome};
            end
            2'b10: begin
                an = 4'b1011;
                if (data_valid)
                    digit_code = {1'b0, data_out};
                else
                    digit_code = 5'd16;
            end
            2'b11: begin
                an = 4'b0111;
                digit_code = {1'b0, data_in};
            end
        endcase
    end


    seven_seg_decoder dec (
        .num(digit_code),
        .seg(seg)
    );

endmodule

module seven_seg_decoder (
    input wire [4:0] num, // 0-15 and 16 Dash
    output reg [6:0] seg
);
    always @(*) begin
        case (num)
            5'd0: seg = 7'b1000000;
            5'd1: seg = 7'b1111001;
            5'd2: seg = 7'b0100100;
            5'd3: seg = 7'b0110000;
            5'd4: seg = 7'b0011001;
            5'd5: seg = 7'b0010010;
            5'd6: seg = 7'b0000010;
            5'd7: seg = 7'b1111000;
            5'd8: seg = 7'b0000000;
            5'd9: seg = 7'b0010000;
            5'd10: seg = 7'b0001000; // A
            5'd11: seg = 7'b0000011; // b
            5'd12: seg = 7'b1000110; // C
            5'd13: seg = 7'b0100001; // d
            5'd14: seg = 7'b0000110; // E
            5'd15: seg = 7'b0001110; // F
            5'd16: seg = 7'b0111111; // Dash
            default: seg = 7'b1111111; // All off
        endcase
    end
endmodule
