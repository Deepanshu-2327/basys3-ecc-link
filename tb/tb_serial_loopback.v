`timescale 1ns / 1ps

module tb_serial_loopback;

  localparam integer CYCLES_PER_TICK= 4;
  localparam integer CLK_PERIOD= 10;

  reg clk;
  reg reset;
  reg start;
  reg [3:0] command_in;
  reg [7:0] error_mask;

  wire serial_line,tx_busy,tx_done,rx_busy;
  wire [7:0] encoded_word,channel_word,received_word,corrected_word;
  wire [3:0] error_weight,command_out;
  wire command_valid,word_valid,no_error,single_error_corrected,double_error_detected,frame_error;

  integer errors= 0;
  integer i,j,k;

  serial_loopback #(
    .CYCLES_PER_TICK(CYCLES_PER_TICK)
  ) dut(
    .clk(clk),
    .reset(reset),
    .start(start),
    .command_in(command_in),
    .error_mask(error_mask),
    .serial_line(serial_line),
    .tx_busy(tx_busy),
    .tx_done(tx_done),
    .rx_busy(rx_busy),
    .encoded_word(encoded_word),
    .channel_word(channel_word),
    .received_word(received_word),
    .corrected_word(corrected_word),
    .error_weight(error_weight),
    .command_out(command_out),
    .command_valid(command_valid),
    .word_valid(word_valid),
    .no_error(no_error),
    .single_error_corrected(single_error_corrected),
    .double_error_detected(double_error_detected),
    .frame_error(frame_error)
  );

  initial clk= 1'b0;
  always #(CLK_PERIOD/2) clk= ~clk;

  initial begin
    #(20000*CLK_PERIOD);
    $display("FAIL: Timeout");
    $finish;
  end

  task send_cmd(input [3:0] c,input [7:0] m);
    begin
      command_in= c;
      error_mask= m;
      @(negedge clk);
      start= 1'b1;
      @(negedge clk);
      start= 1'b0;

      while(!tx_done) @(negedge clk);

      if (rx_busy!==1'b0) begin
        $display("FAIL: rx_busy did not drop in the done cycle");
        errors= errors+1;
      end
    end
  endtask

  initial begin
    $display("Start Testbench Lab 6c");
    reset= 1'b1;
    start= 1'b0;
    command_in= 4'h0;
    error_mask= 8'h00;
    repeat(3) @(negedge clk);
    reset= 1'b0;
    @(negedge clk);

    $display("Test 1: 16 commands no errors");
    for(i= 0; i<16; i= i+1) begin
      send_cmd(i[3:0],8'h00);
      if (command_valid!==1'b1 || no_error!==1'b1 || command_out!==i[3:0]) begin
        $display("FAIL: Test 1 cmd %0h",i);
        errors= errors+1;
      end
    end

    $display("Test 2: Single bit errors");
    for(i= 0; i<4; i= i+1) begin
      case(i)
        0: command_in= 4'h0;
        1: command_in= 4'h5;
        2: command_in= 4'hA;
        3: command_in= 4'hF;
      endcase
      for(j= 0; j<8; j= j+1) begin
        send_cmd(command_in,8'b00000001<<j);
        if (command_valid!==1'b1 || single_error_corrected!==1'b1 || command_out!==command_in) begin
          $display("FAIL: Test 2 cmd %0h bit %0d",command_in,j);
          errors= errors+1;
        end
      end
    end

    $display("Test 3: Double bit errors");
    for(i= 0; i<2; i= i+1) begin
      command_in = (i == 0) ? 4'h3 : 4'hC;
      for(j= 0; j<7; j= j+1) begin
        for(k= j+1; k<8; k= k+1) begin
          send_cmd(command_in, (8'b00000001<<j) | (8'b00000001<<k));
          if (command_valid!==1'b0 || double_error_detected!==1'b1) begin
            $display("FAIL: Test 3 cmd %0h bits %0d,%0d", command_in, j, k);
            errors= errors+1;
          end
        end
      end
    end

    $display("Test 4: Framing error (LOW stop bit)");
    command_in= 4'h7;
    error_mask= 8'h00;
    @(negedge clk);
    start= 1'b1;
    @(negedge clk);
    start= 1'b0;
    for(i= 0; i<9; i= i+1) begin
      while(!dut.bit_tick) @(negedge clk);
      @(negedge clk);
    end
    force dut.serial_line= 1'b0;
    while(!tx_done) @(negedge clk);
    if (frame_error!==1'b1 || word_valid!==1'b0 || command_valid!==1'b0) begin
      $display("FAIL: Test 4 frame error not detected");
      errors= errors+1;
    end
    release dut.serial_line;

    $display("Test 6: Back-to-back chaining");
    command_in= 4'h1;
    error_mask= 8'h00;
    @(negedge clk);
    start= 1'b1;
    @(negedge clk);
    start= 1'b0;
    while(!tx_done) @(negedge clk);
    
    if (command_out!==4'h1 || command_valid!==1'b1) begin
      $display("FAIL: Test 6 frame 1");
      errors= errors+1;
    end

    command_in= 4'h2;
    start= 1'b1;
    @(negedge clk);
    start= 1'b0;
    

    while(!tx_done) @(negedge clk);
    if (command_out!==4'h2 || command_valid!==1'b1) begin
      $display("FAIL: Test 6 frame 2");
      errors= errors+1;
    end

    $display("Test 7: Reset mid-frame");
    command_in= 4'h8;
    @(negedge clk);
    start= 1'b1;
    @(negedge clk);
    start= 1'b0;
    for(i= 0; i<4; i= i+1) begin
      while(!dut.bit_tick) @(negedge clk);
      @(negedge clk);
    end
    reset= 1'b1;
    @(negedge clk);
    reset= 1'b0;
    @(negedge clk);
    if (rx_busy!==1'b0 || tx_busy!==1'b0) begin
      $display("FAIL: Test 7 reset did not clear busy");
      errors= errors+1;
    end

    if (errors==0) $display("TEST RESULT: PASS");
    else $display("TEST RESULT: FAIL (%0d errors)",errors);
    $finish;
  end

endmodule