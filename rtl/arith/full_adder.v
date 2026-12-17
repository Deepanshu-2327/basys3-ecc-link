`timescale 1ns / 1ps

module full_adder (
  input wire a,
  input wire b,
  input wire carryin,
  output wire sum,
  output wire carryout
);
  wire a_xor_b;
  assign a_xor_b = a^b;
  assign sum = a_xor_b ^ carryin;
  assign carryout = (a&b)|(b&carryin)|(carryin&a); // (a&b)|(carryin & a_xor_b)

endmodule
