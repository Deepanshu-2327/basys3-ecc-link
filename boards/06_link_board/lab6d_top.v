`timescale 1ns / 1ps

module lab6d_top #(
  parameter integer STABLE_CYCLES= 1000000,
  parameter integer BIT_CYCLES=10000000,
  parameter integer ANIM_CYCLES= 25000000
)(
  input wire clk,btnC,btnU, //btnu is the reset and btnc is the send button
  input wire [15:0] sw,
  output wire [15:0] led
);

  wire reset;
  synchronizer synch (
    .clk(clk),
    .reset(1'b0),
    .async_in(btnU),
    .sync_out(reset)
  ); // reset is synchronized for other modules reset

  wire press_pulse;

  button_conditioner # (.STABLE_CYCLES(STABLE_CYCLES)) cond (
    .clk(clk),
    .reset(reset),
    .button_in(btnC),
    .debounced_level(),
    .press_pulse(press_pulse),
    .release_pulse()
  );

  wire serial_line,tx_busy,tx_done,rx_busy;
  wire [3:0] command_out;
  wire command_valid,word_valid,no_error,single_error_corrected,double_error_detected,frame_error;



  serial_loopback #(.CYCLES_PER_TICK(BIT_CYCLES)) sero (
    .clk(clk),
    .reset(reset),
    .start(press_pulse),
    .command_in(sw[3:0]),
    .error_mask(sw[11:4]),
    .serial_line(serial_line),
    .rx_busy(rx_busy),
    .tx_busy(tx_busy),
    .tx_done(tx_done),
    .encoded_word(),
    .channel_word(),
    .received_word(),
    .corrected_word(),
    .error_weight(),
    .command_out(command_out),
    .command_valid(command_valid),
    .word_valid(word_valid),
    .no_error(no_error),
    .single_error_corrected(single_error_corrected),
    .double_error_detected(double_error_detected),
    .frame_error(frame_error)
  );

  wire anim_tick;
  tick_generator #(.CYCLES_PER_TICK(ANIM_CYCLES)) ticker (
    .clk(clk),
    .reset(reset),
    .tick(anim_tick)
  );

  wire [1:0] mode_out;
  wire [7:0] led_pattern_out;

  led_controller control(
    .clk(clk),
    .reset(reset),
    .animation_tick(anim_tick),
    .command(command_out),
    .command_valid(command_valid),
    .mode(mode_out),
    .led_pattern(led_pattern_out)
  );

  // decoder's status flags are only valid the moment a frame completes
  //10 ns event so not visible on led
  // use flip flop to hold status of last completed frame

  reg status_no_error,status_single_error,status_rejected;


  always @(posedge clk) begin
    if (reset) begin
      status_no_error<=1'b0;
      status_single_error<= 1'b0;
      status_rejected<= 1'b0;
    end
    else begin
      if (frame_error) begin
        status_rejected<=1'b1;
        status_no_error<=1'b0;
        status_single_error<= 1'b0;
      end else if (word_valid) begin
        status_rejected<=double_error_detected;
        status_no_error<=no_error;
        status_single_error<= single_error_corrected;
      end
    end
  end

  // led assignments
  assign led[7:0] =led_pattern_out;
  assign led[10]= serial_line;
  assign led[11]= tx_busy;
  assign led[12]= rx_busy;
  assign led[13]= status_no_error;
  assign led[14]= status_single_error;
  assign led[15]= status_rejected;
  assign led[9:8]= 2'b0;

endmodule
