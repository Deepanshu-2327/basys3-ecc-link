`timescale 1ns / 1ps

module serial_rx8 (
  input wire clk,reset,bit_tick,serial_in,
  output reg [7:0] data_out,
  output reg word_valid,frame_error,busy
);

  localparam [2:0] WAIT_START= 3'd0;
  localparam [2:0] RECEIVE_DATA= 3'd1;
  localparam [2:0] CHECK_STOP= 3'd2;
  localparam [2:0] VALID_PULSE= 3'd3;
  localparam [2:0] ERROR_PULSE= 3'd4;

  reg [2:0] state,next_state;
  reg [7:0] rx_shreg;
  reg [2:0] bit_cnt;

  always @(*) begin
    next_state= state;
    case(state)
      WAIT_START: begin
        if (bit_tick && !serial_in) next_state= RECEIVE_DATA;
      end
      RECEIVE_DATA: begin
        if (bit_tick && (bit_cnt==3'd7)) next_state= CHECK_STOP;
      end
      CHECK_STOP: begin
        if (bit_tick) begin
          if (serial_in==1'b1) next_state= VALID_PULSE;
          else next_state= ERROR_PULSE;
        end
      end
      VALID_PULSE,ERROR_PULSE: begin
        next_state= WAIT_START;
      end
      default: next_state= WAIT_START;
    endcase
  end

  always @(posedge clk) begin
    if (reset) begin
      state<= WAIT_START;
      data_out<= 8'h00;
      rx_shreg<= 8'h00;
      bit_cnt<= 3'd0;
    end else begin
      state<= next_state;
      case(state)
        WAIT_START: begin
          if (bit_tick && !serial_in) begin
            bit_cnt<= 3'd0;
          end
        end
        RECEIVE_DATA: begin
          if (bit_tick) begin
            rx_shreg<= {serial_in,rx_shreg[7:1]};
            bit_cnt<= bit_cnt+1'b1;
          end
        end
        CHECK_STOP: begin
          if (bit_tick && (serial_in==1'b1)) begin
            data_out<= rx_shreg;
          end
        end
        default: begin
        end
      endcase
    end
  end

  always @(*) begin
    busy= (state==RECEIVE_DATA)||(state==CHECK_STOP);
    word_valid= (state==VALID_PULSE);
    frame_error= (state==ERROR_PULSE);
  end

endmodule
