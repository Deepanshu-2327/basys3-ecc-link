`timescale 1ns / 1ps

module button_conditioner #(
  parameter integer STABLE_CYCLES= 1000000
)(
  input wire clk,reset,button_in,
  output wire debounced_level,
  output wire press_pulse,release_pulse
);
  wire sync;

  synchronizer syn(
    .clk(clk),
    .reset(reset),
    .async_in(button_in),
    .sync_out(sync)
  );

  debouncer # (.STABLE_CYCLES(STABLE_CYCLES)) debo (
    .clk(clk),
    .reset(reset),
    .sync_in(sync),
    .debounced_level(debounced_level)
  );

  edge_detector edg (
    .clk(clk),
    .reset(reset),
    .level(debounced_level),
    .rising_pulse(press_pulse),
    .falling_pulse(release_pulse)
  );

endmodule
