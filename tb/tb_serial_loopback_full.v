`timescale 1ns / 1ps

// Extended self-checking testbench for serial_loopback (TX -> one wire -> RX).
// Expected words come from a reference encoder written here from the parity
// equations, not from the design. A cycle-by-cycle monitor checks protocol rules
// on every frame, and each test below checks the frame-level results.
//
// Run with different bit periods:  iverilog -Ptb_serial_loopback_full.CYCLES_PER_TICK=7 ...

module tb_serial_loopback_full;

  parameter integer CYCLES_PER_TICK = 4;
  localparam integer CLK_PERIOD = 10;
  localparam integer FRAME_CYCLES = 12 * CYCLES_PER_TICK; // a frame plus slack
  localparam integer N_RANDOM = 200;

  reg clk = 1'b0;
  reg reset = 1'b1;
  reg start = 1'b0;
  reg [3:0] command_in = 4'h0;
  reg [7:0] error_mask = 8'h00;

  wire serial_line, tx_busy, tx_done, rx_busy;
  wire [7:0] encoded_word, channel_word, received_word, corrected_word;
  wire [3:0] error_weight, command_out;
  wire command_valid, word_valid, no_error, single_error_corrected;
  wire double_error_detected, frame_error;

  serial_loopback #(.CYCLES_PER_TICK(CYCLES_PER_TICK)) dut (
    .clk(clk), .reset(reset), .start(start),
    .command_in(command_in), .error_mask(error_mask),
    .serial_line(serial_line), .tx_busy(tx_busy), .tx_done(tx_done), .rx_busy(rx_busy),
    .encoded_word(encoded_word), .channel_word(channel_word),
    .received_word(received_word), .corrected_word(corrected_word),
    .error_weight(error_weight), .command_out(command_out),
    .command_valid(command_valid), .word_valid(word_valid),
    .no_error(no_error), .single_error_corrected(single_error_corrected),
    .double_error_detected(double_error_detected), .frame_error(frame_error)
  );

  // A second receiver driven straight from the testbench, used for the
  // framing-error test (the synthesizable design has no way to send a LOW stop bit).
  reg d_reset = 1'b1;
  reg d_in = 1'b1;
  reg [7:0] d_cnt = 8'd0;
  wire d_tick = (d_cnt == CYCLES_PER_TICK - 1);
  wire [7:0] d_received, d_corrected;
  wire [3:0] d_command;
  wire d_cv, d_wv, d_busy, d_ne, d_se, d_de, d_fe;

  always @(posedge clk) d_cnt <= (d_reset || d_tick) ? 8'd0 : d_cnt + 8'd1;

  protected_receiver direct_rx (
    .clk(clk), .reset(d_reset), .bit_tick(d_tick), .serial_in(d_in),
    .received_word(d_received), .corrected_word(d_corrected), .command(d_command),
    .command_valid(d_cv), .word_valid(d_wv), .busy(d_busy),
    .no_error(d_ne), .single_error_corrected(d_se),
    .double_error_detected(d_de), .frame_error(d_fe)
  );

  always #(CLK_PERIOD / 2) clk = ~clk;

  // ---------------------------------------------------------------- reference
  // Codeword position i is bit i-1: {p0, d0, d1, d2, p4, d3, p2, p1}
  function [7:0] ref_encode(input [3:0] d);
    reg [7:0] w;
    begin
      w = 8'h00;
      w[2] = d[3]; w[4] = d[2]; w[5] = d[1]; w[6] = d[0];
      w[0] = w[2] ^ w[4] ^ w[6];   // p1: positions 1,3,5,7
      w[1] = w[2] ^ w[5] ^ w[6];   // p2: positions 2,3,6,7
      w[3] = w[4] ^ w[5] ^ w[6];   // p4: positions 4,5,6,7
      w[7] = ^w[6:0];              // p0: overall even parity
      ref_encode = w;
    end
  endfunction

  function integer popcount(input [7:0] v);
    integer i;
    begin
      popcount = 0;
      for (i = 0; i < 8; i = i + 1) popcount = popcount + v[i];
    end
  endfunction

  // ---------------------------------------------------------------- bookkeeping
  integer errors = 0;
  integer checks = 0;
  integer frames = 0;
  integer cycle = 0;

  task check(input cond, input [8*64-1:0] msg);
    begin
      checks = checks + 1;
      if (!cond) begin
        errors = errors + 1;
        if (errors <= 20) $display("  [FAIL] t=%0t %0s", $time, msg);
      end
    end
  endtask

  // ---------------------------------------------------------------- monitor
  // Samples every signal at the falling edge. The rising edge between two
  // samples saw the values of the earlier sample (convention C3).
  integer cv_count = 0, wv_count = 0, fe_count = 0, done_count = 0;
  integer d_cv_count = 0, d_wv_count = 0, d_fe_count = 0;
  reg [3:0] cv_log [0:4095];
  integer busy_len = 0;
  reg started = 1'b0;
  reg p_reset, p_tick, p_line, p_rxb, p_cv, p_wv, p_fe, p_done, p_d_fe, p_d_wv;

  always @(negedge clk) begin
    cycle = cycle + 1;
    if (command_valid) begin cv_log[cv_count] = command_out; cv_count = cv_count + 1; end
    if (word_valid) wv_count = wv_count + 1;
    if (frame_error) fe_count = fe_count + 1;
    if (tx_done) done_count = done_count + 1;
    if (d_cv) d_cv_count = d_cv_count + 1;
    if (d_wv) d_wv_count = d_wv_count + 1;
    if (d_fe) d_fe_count = d_fe_count + 1;

    if (started && !p_reset) begin
      // events are one cycle wide
      check(!(p_cv && command_valid), "command_valid lasted two cycles");
      check(!(p_wv && word_valid), "word_valid lasted two cycles");
      check(!(p_fe && frame_error), "frame_error lasted two cycles");
      check(!(p_done && tx_done), "tx_done lasted two cycles");
      check(!(p_d_fe && d_fe), "direct rx frame_error lasted two cycles");
      check(!(p_d_wv && d_wv), "direct rx word_valid lasted two cycles");
      // the line moves only at tick edges
      check(p_line === serial_line || p_tick, "serial_line changed between ticks");
      // receiver busy timeline: 1 from edge s to edge s+9
      if (!p_rxb && rx_busy)
        check(p_tick && !p_line, "rx_busy rose without a sampled start bit");
      if (p_rxb && !rx_busy) begin
        check(p_tick, "rx_busy fell away from a tick edge");
        check(word_valid ^ frame_error, "rx_busy fell without exactly one completion event");
        check(busy_len == 9 * CYCLES_PER_TICK, "rx_busy did not last 9 bit periods");
      end
      check(!(rx_busy && (word_valid || frame_error)), "rx_busy high in a completion cycle");
      check(!(tx_busy && tx_done), "tx_busy high in the done cycle");
      // command_valid = word_valid AND data_valid
      check(command_valid === (word_valid && !double_error_detected), "command_valid != word_valid & data_valid");
      // status outputs are one-hot
      check((no_error + single_error_corrected + double_error_detected) == 1, "decoder status not one-hot");
    end
    busy_len = rx_busy ? (p_rxb ? busy_len + 1 : 1) : 0;
    p_reset = reset; p_tick = dut.bit_tick; p_line = serial_line; p_rxb = rx_busy;
    p_cv = command_valid; p_wv = word_valid; p_fe = frame_error; p_done = tx_done;
    p_d_fe = d_fe; p_d_wv = d_wv;
    started = 1'b1;
  end

  // ---------------------------------------------------------------- watchdog
  initial begin
    #(CLK_PERIOD * 4000 * FRAME_CYCLES);
    $display("[TIMEOUT] expected event never occurred");
    $display("TEST RESULT: FAIL (timeout)");
    $finish;
  end

  task wait_cycles(input integer n);
    integer i;
    begin
      for (i = 0; i < n; i = i + 1) @(negedge clk);
    end
  endtask

  // Wait (at falling edges) until the receiver finishes a frame.
  task wait_rx_done;
    integer w;
    begin
      w = 0;
      while (!(word_valid || frame_error) && w < 2 * FRAME_CYCLES) begin
        @(negedge clk); w = w + 1;
      end
      check(w < 2 * FRAME_CYCLES, "frame never completed");
    end
  endtask

  // Send one frame and check everything about it. kind: 0 clean, 1 single, 2 double.
  // The command and mask are scrambled right after start is accepted, so a
  // pass also shows the active frame ignores later input changes.
  task send_frame(input [3:0] c, input [7:0] m);
    integer cv0, wv0, kind;
    reg [7:0] tx_word;
    begin
      kind = popcount(m);
      tx_word = ref_encode(c) ^ m;
      while (tx_busy) @(negedge clk);
      command_in = c; error_mask = m;
      @(negedge clk);
      check(encoded_word === ref_encode(c), "encoded_word wrong");
      check(channel_word === tx_word, "channel_word wrong");
      check(error_weight == kind, "error_weight != mask weight");
      cv0 = cv_count; wv0 = wv_count;
      start = 1'b1;
      @(negedge clk);
      start = 1'b0;
      command_in = ~c; error_mask = ~m;      // must not affect this frame
      wait_rx_done;
      @(negedge clk);
      frames = frames + 1;
      check(wv_count == wv0 + 1, "expected exactly one word_valid");
      check(received_word === tx_word, "received_word != transmitted channel word");
      if (kind < 2) begin
        check(cv_count == cv0 + 1, "expected exactly one command_valid");
        check(cv_log[cv_count - 1] === c, "command_valid carried the wrong command");
        check(corrected_word === ref_encode(c), "corrected_word != original codeword");
        check(kind == 0 ? no_error : single_error_corrected, "wrong decoder status");
      end else begin
        check(cv_count == cv0, "double error produced a command_valid");
        check(double_error_detected, "double error not detected");
      end
    end
  endtask

  // Direct receiver: drive one 10-bit frame, changing the line right after tick edges.
  task d_after_tick;
    begin
      @(negedge clk);
      while (!d_tick) @(negedge clk);
      @(posedge clk); #1;
    end
  endtask

  task d_frame(input [7:0] w, input stop_bit);
    integer i;
    begin
      d_after_tick; d_in = 1'b0;
      for (i = 0; i < 8; i = i + 1) begin d_after_tick; d_in = w[i]; end
      d_after_tick; d_in = stop_bit;
      d_after_tick; d_in = 1'b1;              // stop bit sampled at this edge
      @(negedge clk);                          // completion cycle
    end
  endtask

  // Reset the loopback while a frame is in flight, then check nothing comes out.
  task reset_mid_frame(input integer ticks_after_start, input [8*24-1:0] where);
    integer cv0, wv0, fe0, t;
    begin
      while (tx_busy) @(negedge clk);
      command_in = 4'h6; error_mask = 8'h00;
      @(negedge clk); start = 1'b1; @(negedge clk); start = 1'b0;
      while (serial_line !== 1'b0) @(negedge clk);   // start bit on the line
      for (t = 0; t < ticks_after_start; t = t + 1) begin
        @(negedge clk);
        while (!dut.bit_tick) @(negedge clk);
      end
      @(negedge clk);
      cv0 = cv_count; wv0 = wv_count; fe0 = fe_count;
      reset = 1'b1; @(negedge clk); reset = 1'b0;
      check(!tx_busy && !rx_busy && serial_line, "reset did not return to idle");
      wait_cycles(2 * FRAME_CYCLES);
      check(cv_count == cv0 && wv_count == wv0 && fe_count == fe0, "event after reset");
      $display("  reset during %0s: ok", where);
    end
  endtask

  integer i, j, k, n, cv0, wv0;
  reg [3:0] rc;
  reg [7:0] rm;
  integer seed = 215;

  initial begin
    $display("serial_loopback extended test, CYCLES_PER_TICK=%0d", CYCLES_PER_TICK);
    wait_cycles(3);
    reset = 1'b0; d_reset = 1'b0;
    wait_cycles(2);
    check(serial_line && !tx_busy && !rx_busy && !tx_done && !word_valid, "reset values");

    $display("Test 1: 16 commands, no error");
    for (i = 0; i < 16; i = i + 1) send_frame(i, 8'h00);

    $display("Test 2: 16 commands x 8 single-bit errors");
    for (i = 0; i < 16; i = i + 1)
      for (j = 0; j < 8; j = j + 1) send_frame(i, 8'h01 << j);

    $display("Test 3: 16 commands x 28 double-bit errors");
    for (i = 0; i < 16; i = i + 1)
      for (j = 0; j < 8; j = j + 1)
        for (k = j + 1; k < 8; k = k + 1) send_frame(i, (8'h01 << j) | (8'h01 << k));

    $display("Test 4: LOW stop bit (direct receiver)");
    d_frame(ref_encode(4'h9), 1'b1);
    check(d_wv && d_cv && d_command == 4'h9, "direct rx: good frame not accepted");
    cv0 = d_cv_count; wv0 = d_wv_count; n = d_fe_count;
    d_frame(ref_encode(4'h3), 1'b0);
    check(d_fe && !d_busy, "frame_error not raised in the completion cycle");
    @(negedge clk);
    check(d_fe_count == n + 1 && d_wv_count == wv0 && d_cv_count == cv0, "framing error made a word or command");
    check(d_received === ref_encode(4'h9), "data_out changed after a framing error");
    d_frame(ref_encode(4'h4), 1'b1);
    check(d_wv && d_command == 4'h4, "direct rx did not recover after framing error");

    $display("Test 5: rx_busy timeline, one-cycle events, line changes only at ticks (monitor, every frame)");
    $display("Test 6: consecutive frames, and start in the tx_done cycle");
    send_frame(4'h2, 8'h10);            // corrected
    send_frame(4'h7, 8'h00);            // valid after corrected
    send_frame(4'hB, 8'h41);            // rejected
    send_frame(4'h1, 8'h00);            // valid after rejected
    cv0 = cv_count;
    command_in = 4'hD; error_mask = 8'h00;
    @(negedge clk); start = 1'b1; @(negedge clk); start = 1'b0;
    while (!tx_done) @(negedge clk);
    command_in = 4'h8; start = 1'b1;    // start while done=1
    @(negedge clk); start = 1'b0;
    check(tx_busy, "start in the done cycle was not accepted");
    // the first frame's word_valid came in the same cycle as tx_done
    wait_rx_done; @(negedge clk);
    check(cv_count == cv0 + 2 && cv_log[cv0] == 4'hD && cv_log[cv0 + 1] == 4'h8, "chained frames wrong");
    frames = frames + 2;

    $display("Test 7: reset during start, data and stop bits");
    reset_mid_frame(0, "start bit");
    reset_mid_frame(4, "data bit");
    reset_mid_frame(9, "stop bit");
    send_frame(4'hE, 8'h00);

    $display("Test 8: %0d random frames, commands change between frames", N_RANDOM);
    for (n = 0; n < N_RANDOM; n = n + 1) begin
      rc = $random(seed);
      case ($unsigned($random(seed)) % 3)
        0: rm = 8'h00;
        1: rm = 8'h01 << ($unsigned($random(seed)) % 8);
        default: begin
          j = $unsigned($random(seed)) % 8;
          k = (j + 1 + $unsigned($random(seed)) % 7) % 8;
          rm = (8'h01 << j) | (8'h01 << k);
        end
      endcase
      send_frame(rc, rm);
    end

    wait_cycles(4);
    $display("frames: %0d   checks: %0d   failures: %0d", frames, checks, errors);
    if (errors == 0) $display("TEST RESULT: PASS");
    else $display("TEST RESULT: FAIL (%0d errors)", errors);
    $finish;
  end

endmodule
