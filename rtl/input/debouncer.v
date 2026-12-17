`timescale 1ns / 1ps

module debouncer #(
  parameter integer STABLE_CYCLES=1000000
)(
  input wire clk,reset,sync_in,
  output reg debounced_level
);

  localparam integer width= $clog2(STABLE_CYCLES);
  reg [width-1:0] count;

  always @(posedge clk) begin
    if (reset) begin
      debounced_level<=1'b0;
      count<={width{1'b0}};
    end else begin
      if (sync_in != debounced_level) begin
        if (count==STABLE_CYCLES-1) begin
          debounced_level<= sync_in;
          count<={width{1'b0}};
        end else begin
          count<= count+1'b1;
        end
      end else begin
        count<= {width{1'b0}};
      end
    end
  end
endmodule
