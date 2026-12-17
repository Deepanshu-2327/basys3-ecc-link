
`timescale 1ns / 1ps

module test_bench_conditioner;

  localparam integer N=4;
  localparam integer CLK_PERIOD= 10; //100 MHz clock 10ns

  reg clk;
  reg reset;
  reg button_in;

  wire debounced_level;
  wire press_pulse;
  wire release_pulse;
  wire [7:0] count;
  
  integer errors=0;
  integer press_pulse_count=0;
  integer release_pulse_count=0;

  button_conditioner #(
        .STABLE_CYCLES(N)
    ) condit (
        .clk (clk),
        .reset (reset),
        .button_in (button_in),
        .debounced_level (debounced_level),
        .press_pulse (press_pulse),
        .release_pulse (release_pulse)
    );

  press_counter counter (
        .clk (clk),
        .reset (reset),
        .inc (press_pulse),
        .count (count)
    );

  initial clk=1'b0;
  always #(CLK_PERIOD / 2) clk = ~clk;

  initial begin
        #(2000 * CLK_PERIOD);
        $display("FINAL RESULT: FAIL (%0d errors)\n",errors+ 1);
        $finish;
  end

  always @(posedge clk) begin
    if (press_pulse) press_pulse_count<= press_pulse_count+ 1;
    if (release_pulse) release_pulse_count<= release_pulse_count+ 1;
    end

  initial begin
    $dumpfile("test_bench_conditioner.vcd");
    $dumpvars(0, test_bench_conditioner);

    reset= 1'b1;
    button_in= 1'b0;
    repeat (3) @(negedge clk);
    reset = 1'b0;
    @(negedge clk);

    $display("Start");

    if (debounced_level !== 1'b0 || press_pulse !== 1'b0 || release_pulse !== 1'b0 || count!== 8'h00) begin
            $display("[FAIL] Test 1: Reset state incorrect.");
            errors = errors + 1;
    end

    button_in = 1'b1;

    repeat (N + 1) @(negedge clk);
    if (debounced_level !== 1'b0) begin
        $display("[FAIL] Test 1: Level asserted too early.");
        errors = errors + 1;
    end

    @(negedge clk);
    if (debounced_level !== 1'b1 || press_pulse !== 1'b1) begin
        $display("[FAIL] Test 1: Level/pulse did not assert at exact (N + 2) edge.");
        errors = errors + 1;
    end

    @(negedge clk);
    if (press_pulse !== 1'b0) begin
        $display("[FAIL] Test 1: press_pulse stayed high for more than one cycle.");
        errors = errors + 1;
    end


    button_in = 1'b0;
    repeat (N + 2) @(negedge clk);
    if (debounced_level !== 1'b0 || release_pulse !== 1'b1) begin
        $display("[FAIL] Test 1: Clean release failed.");
        errors = errors + 1;
    end
    @(negedge clk);

    press_pulse_count   = 0;
    release_pulse_count = 0;

    button_in = 1'b1;
    repeat (N + 4) @(negedge clk);
    button_in = 1'b0;
    repeat (N + 4) @(negedge clk);

    if (press_pulse_count !== 1 || release_pulse_count !== 1) begin
      $display("[FAIL] Test 2: Pulse counts incorrect (press=%0d, release=%0d).", press_pulse_count, release_pulse_count);
      errors = errors + 1;
    end

    press_pulse_count   = 0;
    release_pulse_count = 0;

    button_in = 1'b1;
    repeat (N - 1) @(negedge clk);
    button_in = 1'b0;
    repeat (N + 4) @(negedge clk);

    if (debounced_level !== 1'b0 || press_pulse_count !== 0) begin
      $display("[FAIL] Test 3: Glitch of (N-1) cycles was not rejected.");
      errors = errors + 1;
    end

    press_pulse_count   = 0;
    release_pulse_count = 0;
    button_in = 1'b1;
    repeat (N) @(negedge clk);
    button_in = 1'b0;
    repeat (N + 4) @(negedge clk);

    if (press_pulse_count !== 1 || release_pulse_count !== 1) begin
      $display("[FAIL] Test 3: Pulse of N cycles was not accepted.");
      errors = errors + 1;
      end

      press_pulse_count = 0;

    button_in = 1'b1; repeat (2) @(negedge clk);
    button_in = 1'b0; repeat (1) @(negedge clk);
    button_in = 1'b1; repeat (1) @(negedge clk);
    button_in = 1'b0; repeat (2) @(negedge clk);
    button_in = 1'b1; // Settle HIGH
    repeat (N + 5) @(negedge clk);
    if (press_pulse_count !== 1 || debounced_level !== 1'b1) begin
      $display("[FAIL] Test 4: Bouncing press did not produce exactly 1 pulse.");
      errors = errors + 1;
    end

      repeat (120) @(negedge clk);
    if (press_pulse_count !== 1) begin
        $display("[FAIL] Test 5: Extra pulses generated while held HIGH.");
        errors = errors + 1;
    end

      release_pulse_count = 0;

    button_in = 1'b0; repeat (2) @(negedge clk);
    button_in = 1'b1; repeat (1) @(negedge clk);
    button_in = 1'b0; repeat (1) @(negedge clk);
    button_in = 1'b1; repeat (2) @(negedge clk);
    button_in = 1'b0; // Settle LOW
    repeat (N + 5) @(negedge clk);

    if (release_pulse_count !== 1 || debounced_level !== 1'b0) begin
        $display("[FAIL] Test 6: Bouncing release did not produce exactly 1 pulse.");
        errors = errors + 1;
    end

    reset = 1'b1;
    repeat (2) @(negedge clk);
    reset = 1'b0;
    @(negedge clk);

    repeat (3) begin
        button_in = 1'b1;
        repeat (N + 4) @(negedge clk);
        button_in = 1'b0;
        repeat (N + 4) @(negedge clk);
    end

    if (count !== 8'd3) begin
        $display("[FAIL] Test 7: Counter mismatch. Expected 3, got %0d.", count);
        errors = errors + 1;
    end

    press_pulse_count   = 0;
    release_pulse_count = 0;

    button_in = 1'b1;
    repeat (N + 1) @(negedge clk);
    if (debounced_level !== 1'b0) begin
        $display("[FAIL] Test 8a: Level accepted before reset.");
        errors = errors + 1;
    end

    reset = 1'b1;
    @(negedge clk);
    if (debounced_level !== 1'b0 || press_pulse !== 1'b0 || release_pulse !== 1'b0) begin
        $display("[FAIL] Test 8a: Level/pulse produced by reset.");
        errors = errors + 1;
    end
    reset = 1'b0;

    repeat (N + 1) @(negedge clk);
    if (debounced_level !== 1'b0) begin
        $display("[FAIL] Test 8a: Qualification did not restart from zero after reset.");
        errors = errors + 1;
    end

    @(negedge clk);
    if (debounced_level !== 1'b1 || press_pulse !== 1'b1 || release_pulse !== 1'b0) begin
        $display("[FAIL] Test 8a: Not accepted at exact (N + 2) edge after reset.");
        errors = errors + 1;
    end

    @(negedge clk);
    if (press_pulse_count !== 1 || release_pulse_count !== 0) begin
        $display("[FAIL] Test 8a: Pulse counts incorrect (press=%0d, release=%0d).",
                 press_pulse_count, release_pulse_count);
        errors = errors + 1;
    end

    button_in = 1'b0;
    repeat (N + 4) @(negedge clk);

    press_pulse_count   = 0;
    release_pulse_count = 0;
    button_in = 1'b1;
    reset = 1'b1;
    repeat (4) @(negedge clk);
    reset = 1'b0;

    repeat (N + 1) @(negedge clk);
    if (debounced_level !== 1'b0) begin
        $display("[FAIL] Test 8b: Level asserted before (N + 2) edges after reset release.");
        errors = errors + 1;
    end

    @(negedge clk);
    if (debounced_level !== 1'b1 || press_pulse !== 1'b1 || release_pulse !== 1'b0) begin
        $display("[FAIL] Test 8b: Not accepted at exact (N + 2) edge after reset.");
        errors = errors + 1;
    end

    @(negedge clk);
    if (press_pulse_count !== 1 || release_pulse_count !== 0) begin
        $display("[FAIL] Test 8b: Pulse counts incorrect after reset while HIGH.");
        errors = errors + 1;
    end

    button_in = 1'b0;
    repeat (N + 4) @(negedge clk);

    if (errors === 0) $display("TEST RESULT: PASS");
    else $display("TEST RESULT: FAIL (%0d errors)", errors);
    $finish;
  end
endmodule
