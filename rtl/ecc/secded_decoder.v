`timescale 1ns / 1ps

module secded_decoder (
    input wire [7:0] received,
    output wire [3:0] data_out,
    output wire [7:0] corrected_codeword,
    output wire [2:0] syndrome,
    output wire no_error,
    output wire single_error_corrected,
    output wire double_error_detected,
    output wire data_valid
);
  wire s0=received[0]^received[2]^received[4]^received[6];
  wire s1=received[1]^received[2]^received[5]^received[6];
  wire s2=received[3]^received[4]^received[5]^received[6];

  assign syndrome={s2,s1,s0};

  wire P= ^received; //to take xor of all biuts

  wire s_is_zero= (syndrome==3'b000);

  assign no_error= s_is_zero &(~P);
  assign single_error_corrected= P;
  assign double_error_detected= (~P) &(~s_is_zero);
  assign data_valid= ~double_error_detected; // as mentioned in lab q

  wire [7:0] mask;

  assign mask = single_error_corrected ? (syndrome == 3'b000 ? 8'b1000_0000 : (8'b0000_0001 << (syndrome - 1))) : 8'b0000_0000;
  assign corrected_codeword=mask^received;
        //{d3,d2,d1,d0}    from positions 3,5,6,7
  assign data_out={corrected_codeword[2],corrected_codeword[4],corrected_codeword[5],corrected_codeword[6]};
endmodule
