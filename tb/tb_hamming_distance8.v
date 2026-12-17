
`timescale 1ns/1ps

module tb_hamming_distance8();

    reg  [7:0] A;
    reg  [7:0] B;
    reg  [3:0] threshold;

    wire [7:0] difference;
    wire [3:0] distance;
    wire equal;
    wire within_threshold;

    integer a_val, b_val, th_idx, bit_idx;


    reg [7:0] exp_diff;
    reg [3:0] exp_dist;
    reg exp_eq;
    reg exp_within;


    integer passed;
    integer failed;


    reg [3:0] test_thresholds [0:5];


    hamming_distance8 uut (
        .A(A),
        .B(B),
        .threshold(threshold),
        .difference(difference),
        .distance(distance),
        .equal(equal),
        .within_threshold(within_threshold)
    );

    initial begin
        passed = 0;
        failed = 0;

        test_thresholds[0] = 4'd0;
        test_thresholds[1] = 4'd2;
        test_thresholds[2] = 4'd4;
        test_thresholds[3] = 4'd8;
        test_thresholds[4] = 4'd9;
        test_thresholds[5] = 4'd15;

        $display("Starting tests across 65,536 A-B pairs...");

        //256 x 256
        for (a_val = 0; a_val < 256; a_val = a_val + 1) begin
            for (b_val = 0; b_val < 256; b_val = b_val + 1) begin
                for (th_idx = 0; th_idx < 6; th_idx = th_idx + 1) begin

                    A = a_val[7:0];
                    B = b_val[7:0];
                    threshold = test_thresholds[th_idx];

                    #1;

                    exp_diff   = A ^ B;
                    exp_eq     = (A == B);
                    exp_dist   = 0;

                    for (bit_idx = 0; bit_idx < 8; bit_idx = bit_idx + 1) begin
                        exp_dist = exp_dist + exp_diff[bit_idx];
                    end

                    exp_within = (exp_dist <= threshold);

                    if ((difference!== exp_diff) ||
                        (distance!== exp_dist) ||
                        (equal!== exp_eq) ||
                        (within_threshold !== exp_within)) begin

                      if (failed < 5) begin
                        $display("Mismatch");
                        end
                        failed = failed+1;
                    end else begin
                        passed = passed+1;
                    end

                end
            end
        end


      $display("summary");
      $display("total tests evaluated:%0d",passed+failed);
      $display("total passed:%0d",passed);
      $display("total failed:%0d",failed);
        if (failed == 0)
          $display("final result: all passed");
        else
          $display("final result: failed");


        $finish;
    end

endmodule