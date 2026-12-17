`timescale 1ns / 1ps

module hamming_distance8 (
input wire [7:0] A,
input wire [7:0] B,
input wire [3:0] threshold,
output wire [7:0] difference,
output wire [3:0] distance,
output wire equal,
output wire within_threshold
);

  assign difference = A ^ B;

  wire [1:0] half1,half2,half3,half4 ;

  half_adder h0 (difference[0],difference[1],half1[0],half1[1]);
  half_adder h1 (difference[2],difference[3],half2[0],half2[1]);
  half_adder h2 (difference[4],difference[5],half3[0],half3[1]);
  half_adder h3 (difference[6],difference[7],half4[0],half4[1]);


  wire [2:0] stag2_0, stag2_1;

  ripple_cadder_2 r0 (half1,half2,stag2_0);
  ripple_cadder_2 r1 (half3,half4,stag2_1);


  ripple_cadder_3 r3 (stag2_0,stag2_1,distance);

  compare_8 c1 (A,B,equal);
  compare_4_le c2 (distance,threshold,within_threshold);

endmodule
