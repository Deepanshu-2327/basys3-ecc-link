`timescale 1ns / 1ps

module protected_transmitter (
  input wire clk,reset,bit_tick,start,
  input wire [3:0] command,
  input wire [7:0] error_mask,
  output wire serial_out,busy,done,
  output wire [7:0] encoded_word,channel_word,
  output wire [3:0] error_weight
);

  secded_encoder enco (
    .data_in(command),
    .codeword(encoded_word)
  );

  assign channel_word= encoded_word ^ error_mask;

  hamming_distance8 dista (
    .A(encoded_word),
    .B(channel_word),
    .threshold(4'd1),
    .distance(error_weight)
  );

  serial_tx8 tx(
    .clk(clk),
    .reset(reset),
    .bit_tick(bit_tick),
    .start(start),
    .data_in(channel_word),
    .serial_out(serial_out),
    .busy(busy),
    .done(done)
  );

endmodule
