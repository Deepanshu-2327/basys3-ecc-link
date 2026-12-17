`timescale 1ns / 1ps

module ripple_cadder_3(
  input wire [2:0] a,
  input wire [2:0] b,
  output wire [3:0] sum
);
  wire c1,c2;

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
    .carryout(c2)
  );

  full_adder f3(
    .a(a[2]),
    .b(b[2]),
    .carryin(c2),
    .sum(sum[2]),
    .carryout(sum[3])
  );

endmodule
