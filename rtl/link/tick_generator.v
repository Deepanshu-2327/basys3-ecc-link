`timescale 1ns / 1ps

module tick_generator #(
    parameter integer CYCLES_PER_TICK = 10
) (
    input wire clk, reset,
    output reg tick
);

  localparam integer width= $clog2(CYCLES_PER_TICK);
  reg [width-1:0] count;

  always @(posedge clk) begin
    if (reset) begin
      count<= {width{1'b0}};
    end else if (count== CYCLES_PER_TICK-1) begin
      count<= {width{1'b0}};
    end else begin
      count<= count+1'b1;
    end
  end

  always @(*) begin
    tick= (count== CYCLES_PER_TICK-1);
  end

endmodule
