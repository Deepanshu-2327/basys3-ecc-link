`timescale 1ns / 1ps

module serial_tx8 (
    input wire clk, reset, bit_tick, start,
    input wire [7:0] data_in,
    output wire serial_out,
    output reg busy, done
);
  localparam [2:0] IDLE=3'd0;
  localparam [2:0] WAIT_TICK=3'd1;
  localparam [2:0] START=3'd2;
  localparam [2:0] DATA=3'd3;
  localparam [2:0] STOP=3'd4;
  localparam [2:0] COMPLETE=3'd5;

  reg[2:0] state,next_state;
  reg[7:0] sh_reg;
  reg[2:0] bit_count;

  always @(*) begin
    next_state= state;

    case(state)
      IDLE: begin
        if (start) next_state= WAIT_TICK;
      end

      WAIT_TICK: begin
        if (bit_tick) next_state= START;
      end

      START: begin
        if (bit_tick) next_state=DATA;
      end

      DATA: begin
        if (bit_tick && (bit_count==3'd7))
          next_state= STOP;
      end

      STOP: begin
        if (bit_tick) next_state= COMPLETE;
      end

      COMPLETE: begin
        if (start) next_state= WAIT_TICK;
        else next_state= IDLE;
      end

      default: next_state= IDLE;
    endcase
  end

  always @(posedge clk) begin
    if (reset) begin
      state<= IDLE;
      sh_reg<= 8'h00;
      bit_count<= 3'd0;

    end else begin
      state<= next_state;

      case (state)

        IDLE,COMPLETE: begin
          if (start) begin
            sh_reg<= data_in;
            bit_count<= 3'd0;
          end
        end

        DATA:begin
          if (bit_tick) begin
            sh_reg<= {1'b0,sh_reg[7:1]};
            bit_count<= bit_count+1'b1;
          end
        end

        default: begin
          // for holding data and count
        end
      endcase
    end
  end


  assign serial_out= (state==START) ? 1'b0: (state==DATA) ? sh_reg[0]: 1'b1;

  always @(*) begin
    case(state)
      WAIT_TICK,START,DATA,STOP: begin
        busy=1'b1;
        done=1'b0;
      end

      COMPLETE: begin
        busy=1'b0;
        done=1'b1;
      end

      default: begin
        busy=1'b0;
        done=1'b0;
      end

    endcase
  end

endmodule
