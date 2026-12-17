module segment_display_tb();

    reg [9:0] sw;
    wire [6:0] seg;
    wire [3:0] an;

    segment_display UUT (
        .sw(sw),
        .seg(seg),
        .an(an)
    );

    initial $monitor("t=%0t  sw=%b -> seg=%b an=%b", $time, sw, seg, an);

    initial begin

        sw = 10'b0000000000;

        // Individual switch tests
        #10 sw = 10'b0000000001;
        #10 sw = 10'b0000000010; // SW1 ON -> Displays '1'
        #10 sw = 10'b0000001000; // SW3 ON -> Displays '3'
        #10 sw = 10'b1000000000; 

        // multiple switches ON
        #10 sw = 10'b1010000000; // SW9 and SW7 ON -> Priority displays '9'
        #10 sw = 10'b0000100100; // SW5 and SW2 ON -> Priority displays '5'

        // Reset to all switches OFF
        #10 sw = 10'b0000000000; // blank display

    end
endmodule