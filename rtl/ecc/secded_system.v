`timescale 1ns / 1ps

module secded_system (
    input wire [3:0] data_in,
    input wire [7:0] error_mask,
    output wire [7:0] codeword,
    output wire [7:0] received,
    output wire [7:0] corrected_codeword,
    output wire [3:0] data_out,
    output wire [2:0] syndrome,
    output wire [3:0] error_weight,
    output wire no_error,
    output wire single_error_corrected,
    output wire double_error_detected,
    output wire data_valid
);

  secded_encoder enco1(
    .data_in(data_in),
    .codeword(codeword)
  );

  assign received=codeword^error_mask;

  wire [7:0] diff;
  wire eq;
  wire within_thresh;

  hamming_distance8 hammer( codeword,received,4'b0001,diff,error_weight,eq,within_thresh);

  secded_decoder decod1( received,data_out,corrected_codeword,syndrome,no_error,single_error_corrected,double_error_detected,data_valid);
endmodule
