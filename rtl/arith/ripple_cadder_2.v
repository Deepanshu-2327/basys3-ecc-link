`timescale 1ns / 1ps

module ripple_cadder_2(
  input wire [1:0] a,
  input wire [1:0] b,
  output wire [2:0] sum
);
  wire c1;

  half_adder h1(
    .a(a[0]),
    .b(b[0]),
    .sum(sum[0]),
    .carryout(c1)
  );

  full_adder f2(
    .a(a[1]),
    .b(b[1]),
    .carryin(c1),
    .sum(sum[1]),
    .carryout(sum[2])
  );
endmodule
