`timescale 1ns / 1ps

module secded_encoder (
    input wire [3:0] data_in,
    output wire [7:0] codeword
);
  wire d3=data_in[3];
  wire d2=data_in[2];
  wire d1=data_in[1];
  wire d0=data_in[0];

  wire p1=d3^d2^d0;
  wire p2=d3^d1^d0;
  wire p4=d2^d1^d0;
  wire p0=d1^d2^d3;

  assign codeword={p0,d0,d1,d2,p4,d3,p2,p1};
endmodule
