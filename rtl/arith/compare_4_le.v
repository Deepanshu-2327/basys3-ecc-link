`timescale 1ns / 1ps

module compare_4_le(
  input wire [3:0] d,
  input wire [3:0] t,
  output wire le
);

  wire [3:0] eq_bit;
  wire [3:0] lt_bit;

  wire d_lt;
  wire d_eq;

  assign eq_bit = ~(d ^ t);
  assign lt_bit = (~d) & t;

  assign d_lt = lt_bit[3] | (eq_bit[3] & lt_bit[2]) | (eq_bit[3] & eq_bit[2] & lt_bit[1]) |
                (eq_bit[3] & eq_bit[2] & eq_bit[1] & lt_bit[0]);

  assign d_eq = & eq_bit;

  assign le = d_lt | d_eq;

endmodule
