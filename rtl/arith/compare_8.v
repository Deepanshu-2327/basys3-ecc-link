`timescale 1ns / 1ps

module compare_8 (
  input wire [7:0] a,
  input wire [7:0] b,
  output wire eq
);
  assign eq= &(a ~^ b);

endmodule
