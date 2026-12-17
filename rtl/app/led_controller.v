`timescale 1ns / 1ps

module led_controller (
  input wire clk,reset,animation_tick,
  input wire [3:0] command,
  input wire command_valid,
  output reg [1:0] mode,
  output reg [7:0] led_pattern
);

  always @(posedge clk) begin
    if (reset) begin
      mode<= 2'd0;
      led_pattern<= 8'h00;
    end
    else begin
      if (command_valid==1 && (command <=4'h3)) begin
        mode<= command[1:0];
        case (command)
          4'h0: led_pattern<=8'h00;
          4'h1: led_pattern<=8'hFF;
          4'h2: led_pattern<=8'hAA;
          4'h3: led_pattern<=8'b00000001; // default not required mp
        endcase
      end else if (animation_tick==1) begin
        case (mode)
          2'd2: begin
            if (led_pattern==8'hAA) led_pattern<=8'h55;
            else led_pattern<= 8'hAA;
          end

          2'd3: led_pattern <= {led_pattern[6:0],led_pattern[7]};
          //again default not needed

        endcase
      end
    end
  end
endmodule
