`timescale 1ns / 1ps

module half_adder(
  input wire a,
  input wire b,
  output wire sum,
  output wire carryout
);
  assign sum = a^b;
  assign carryout = a&b;

endmodule
