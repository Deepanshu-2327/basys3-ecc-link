`timescale 1ns/1ps

module tb_secded_system();

    reg  [3:0] data_in;
    reg  [7:0] error_mask;

    wire [7:0] codeword;
    wire [7:0] received;
    wire [7:0] corrected_codeword;
    wire [3:0] data_out;
    wire [2:0] syndrome;
    wire [3:0] error_weight;
    wire       no_error;
    wire       single_error_corrected;
    wire       double_error_detected;
    wire       data_valid;

    integer d_val, b1, b2;
    integer passed;
    integer failed;


    secded_system uut (
        .data_in(data_in),
        .error_mask(error_mask),
        .codeword(codeword),
        .received(received),
        .corrected_codeword(corrected_codeword),
        .data_out(data_out),
        .syndrome(syndrome),
        .error_weight(error_weight),
        .no_error(no_error),
        .single_error_corrected(single_error_corrected),
        .double_error_detected(double_error_detected),
        .data_valid(data_valid)
    );

    initial begin
        passed = 0;
        failed = 0;
      	b1=0;b2=0;


        for (d_val = 0; d_val < 16; d_val = d_val + 1) begin
            data_in = d_val[3:0];

            error_mask = 8'b00000000;
            #1; 

            if ((error_weight != 4'd0) ||
                (no_error != 1'b1) ||
                (single_error_corrected != 1'b0) ||
                (double_error_detected != 1'b0) ||
                (data_valid != 1'b1) ||
                (data_out != data_in) ||
                (corrected_codeword != codeword)) begin

                failed = failed + 1;
            end else begin
                passed = passed + 1;
            end


            for (b1 = 0; b1 < 8; b1 = b1 + 1) begin
                error_mask = (8'b00000001 << b1);
                #1; 

                if ((error_weight != 4'd1) ||
                    (no_error != 1'b0) ||
                    (single_error_corrected != 1'b1) ||
                    (double_error_detected != 1'b0) ||
                    (data_valid != 1'b1) ||
                    (data_out != data_in) ||
                    (corrected_codeword != codeword)) begin


                    failed = failed + 1;
                end else begin
                    passed = passed + 1;
                end
            end

            for (b1 = 0; b1 < 8; b1 = b1 + 1) begin
                for (b2 = b1 + 1; b2 < 8; b2 = b2 + 1) begin
                    error_mask = (8'b00000001 << b1) | (8'b00000001 << b2);
                    #1; 

                    if ((error_weight != 4'd2) ||
                        (no_error != 1'b0) ||
                        (single_error_corrected != 1'b0) ||
                        (double_error_detected != 1'b1) ||
                        (data_valid != 1'b0)) begin

                        failed = failed + 1;
                    end else begin
                        passed = passed + 1;
                    end
                end
            end

        end

        $display("summary");
        $display("total tests evaluated:%0d", passed + failed);
        $display("total passed:%0d", passed);
        $display("total failed:%0d", failed);


        $finish;
    end

endmodule