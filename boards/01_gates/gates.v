`timescale 1ns / 1ps

module AND_gate (
    input a,
    input b,
    input c,
    input d,
    input e,
    output x,
    output y,
    output z);
    assign x = a & b;
    assign y = c|d;
    assign z = ~ e;
endmodule
