`timescale 1ns / 1ps

module serial_loopback #(
  parameter integer CYCLES_PER_TICK= 10
)(
  input wire clk,
  input wire reset,
  input wire start,
  input wire [3:0] command_in,
  input wire [7:0] error_mask,
  output wire serial_line,tx_busy,tx_done,rx_busy,
  output wire [7:0] encoded_word,channel_word,received_word,corrected_word,
  output wire [3:0] error_weight,command_out,
  output wire command_valid,word_valid,no_error,single_error_corrected,double_error_detected,frame_error
);

  wire bit_tick;

  tick_generator #(
    .CYCLES_PER_TICK(CYCLES_PER_TICK)
  ) u_tick(
    .clk(clk),
    .reset(reset),
    .tick(bit_tick)
  );

  protected_transmitter u_tx(
    .clk(clk),
    .reset(reset),
    .bit_tick(bit_tick),
    .start(start),
    .command(command_in),
    .error_mask(error_mask),
    .serial_out(serial_line),
    .busy(tx_busy),
    .done(tx_done),
    .encoded_word(encoded_word),
    .channel_word(channel_word),
    .error_weight(error_weight)
  );

  protected_receiver u_rx(
    .clk(clk),
    .reset(reset),
    .bit_tick(bit_tick),
    .serial_in(serial_line),
    .received_word(received_word),
    .corrected_word(corrected_word),
    .command(command_out),
    .command_valid(command_valid),
    .word_valid(word_valid),
    .busy(rx_busy),
    .no_error(no_error),
    .single_error_corrected(single_error_corrected),
    .double_error_detected(double_error_detected),
    .frame_error(frame_error)
  );

endmodule
