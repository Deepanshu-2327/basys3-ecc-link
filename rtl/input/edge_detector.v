`timescale 1ns / 1ps

module edge_detector (
  input wire clk,reset,level,
  output wire rising_pulse,falling_pulse
);

  reg prev_level;
  always @(posedge clk) begin
    if (reset) begin
      prev_level <= 1'b0;
    end
    else begin
      prev_level<=level;
    end
  end

  assign rising_pulse= level & (~prev_level);
  assign falling_pulse= (~level) & prev_level;
endmodule
