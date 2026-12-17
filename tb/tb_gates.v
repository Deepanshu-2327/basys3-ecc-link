// AND_gate_tb.v (testbench)
module AND_gate_tb ();
// In this TB modeling Style, the test bench instantiates the DUT as a component
// and passes the inputs from a separate verilog module at instantiation
    reg a, b, c, d, e; // a, b are storage elements
    wire x, y, z; // c is the output
// connecting testbench signals with AND_gate
    AND_gate UUT (
        .a (a),
        .b (b),
        .c (c),
        .d (d),
        .e (e),
        .x (x),
        .y (y),
        .z (z)
    );
    initial $monitor("t=%0t  a=%b b=%b -> AND=%b | c=%b d=%b -> OR=%b | e=%b -> NOT=%b", $time, a, b, x, c, d, y, e, z);

    initial begin
        // inputs
        // 00 at 0 ns
        a = 0;
        b = 0;
        c = 0;
        d = 0;
        e = 0;
        // 01 at 20 ns, as b is 0 at 20 ns and a is changed to 1 at 20 ns
        #20 a = 1; c = 1; e = 1;
        // 10 at 40 ns
        #20 b = 0; a = 0; d = 1; e = 0;
        // 11 at 60 ns
        #20 a = 1; b = 1; c = 0;
    end
endmodule