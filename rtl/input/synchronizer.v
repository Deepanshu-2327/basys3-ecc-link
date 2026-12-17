`timescale 1ns / 1ps

module synchronizer (
  input wire clk,reset,async_in,
  output wire sync_out
);
  reg stage1;
  reg stage2;

  always @(posedge clk) begin
    if (reset) begin
      stage1<= 1'b0;
      stage2<= 1'b0;
    end
    else begin
      stage1<= async_in;
      stage2 <= stage1;
    end
  end

  assign sync_out= stage2;
endmodule
