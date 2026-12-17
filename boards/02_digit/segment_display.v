`timescale 1ns / 1ps

module segment_display (
    input wire [9:0] sw,      // switch inputs
    output reg [6:0] seg,    // cathode outputs
    output wire [3:0] an    // anode outputs
);

    assign an = 4'b1110; // using only 1 display for representing single digit

    always @(*) begin   // assigning each switch the segments to activate and according to priority



        if (sw[9]) begin
            seg = 7'b0010000;
        end else if (sw[8]) begin
            seg = 7'b0000000;
        end else if (sw[7]) begin
            seg = 7'b1111000;
        end else if (sw[6]) begin
            seg = 7'b0000010;
        end else if (sw[5]) begin
            seg = 7'b0010010;
        end else if (sw[4]) begin
            seg = 7'b0011001;
        end else if (sw[3]) begin
            seg = 7'b0110000;
        end else if (sw[2]) begin
            seg = 7'b0100100;
        end else if (sw[1]) begin
            seg = 7'b1111001;
        end else if (sw[0]) begin
            seg = 7'b1000000;
        end else begin
            seg = 7'b1111111;
        end
    end
endmodule
