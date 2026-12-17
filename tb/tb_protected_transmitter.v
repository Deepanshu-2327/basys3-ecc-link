`timescale 1ns / 1ps

module tb_protected_transmitter;

    // -------------------------------------------------------------------------
    // Parameters & Signals
    // -------------------------------------------------------------------------
    parameter integer CYCLES_PER_TICK = 4;  // Fast simulation baud rate
    localparam integer CLK_PERIOD      = 10; // 100 MHz clock (10 ns)

    reg        clk;
    reg        reset;
    reg        start;
    reg  [3:0] command;
    reg  [7:0] error_mask;

    wire       tick;
    wire       serial_out;
    wire       busy;
    wire       done;
    wire [7:0] encoded_word;
    wire [7:0] channel_word;
    wire [3:0] error_weight;

    integer errors = 0;
    integer i, cmd_idx;

    // -------------------------------------------------------------------------
    // Device Under Test (DUT) Instantiations
    // -------------------------------------------------------------------------
    tick_generator #(
        .CYCLES_PER_TICK(CYCLES_PER_TICK)
    ) dut_tick (
        .clk   (clk),
        .reset (reset),
        .tick  (tick)
    );

    protected_transmitter dut_tx (
        .clk          (clk),
        .reset        (reset),
        .bit_tick     (tick),
        .start        (start),
        .command      (command),
        .error_mask   (error_mask),
        .serial_out   (serial_out),
        .busy         (busy),
        .done         (done),
        .encoded_word (encoded_word),
        .channel_word (channel_word),
        .error_weight (error_weight)
    );

    // -------------------------------------------------------------------------
    // Clock Generation & Watchdog Timer (Convention C7)
    // -------------------------------------------------------------------------
    initial clk = 1'b0;
    always #(CLK_PERIOD / 2) clk = ~clk;

    // Watchdog: Prevents infinite simulation hang if an event fails to occur
    initial begin
        #(30000 * CLK_PERIOD);
        $display("\n[TIMEOUT] Watchdog triggered! Expected event never occurred.");
        $display("FINAL RESULT: FAIL (%0d errors)\n", errors + 1);
        $finish;
    end

    // -------------------------------------------------------------------------
    // Independent Expected Codeword Function (Matches your Lab 5a Encoder)
    // -------------------------------------------------------------------------
    function [7:0] get_expected_codeword(input [3:0] din);
        reg d3, d2, d1, d0;
        reg p1, p2, p4, p0;
        begin
            d3 = din[3];
            d2 = din[2];
            d1 = din[1];
            d0 = din[0];

            p1 = d3 ^ d2 ^ d0;
            p2 = d3 ^ d1 ^ d0;
            p4 = d2 ^ d1 ^ d0;
            p0 = d1 ^ d2 ^ d3;

            get_expected_codeword = {p0, d0, d1, d2, p4, d3, p2, p1};
        end
    endfunction

    // Independent Hamming weight function to verify error_weight
    function [3:0] get_expected_weight(input [7:0] mask);
        integer k;
        begin
            get_expected_weight = 4'd0;
            for (k = 0; k < 8; k = k + 1) begin
                if (mask[k]) get_expected_weight = get_expected_weight + 1'b1;
            end
        end
    endfunction

    // -------------------------------------------------------------------------
    // Reusable Frame Verification Task
    // -------------------------------------------------------------------------
    task send_and_verify_frame(
        input [3:0]    tx_cmd,
        input [7:0]    tx_mask,
        input [40*8:1] tag
    );
        reg [7:0] exp_word;
        reg [3:0] exp_wt;
        integer b, cycle_k;
        begin
            command    = tx_cmd;
            error_mask = tx_mask;
            exp_word   = get_expected_codeword(tx_cmd) ^ tx_mask;
            exp_wt     = get_expected_weight(tx_mask);

            // Check combinational monitors before transmission
            #1;
            if (error_weight !== exp_wt || channel_word !== exp_word) begin
                $display("  [FAIL] %0s: Monitor mismatch. wt=%0d (exp %0d), channel_word=%b (exp %b)",
                         tag, error_weight, exp_wt, channel_word, exp_word);
                errors = errors + 1;
            end

            // Ensure start does not accidentally coincide with tick during normal tests
            while (tick) @(negedge clk);

            // Assert start for exactly one clock cycle at falling edge
            @(negedge clk);
            start = 1'b1;
            @(negedge clk);
            start = 1'b0;

            // Just after edge a: busy must be 1, serial_out must remain 1 (idle)
            if (busy !== 1'b1 || serial_out !== 1'b1) begin
                $display("  [FAIL] %0s: After Edge a: busy=%b (exp 1), serial_out=%b (exp 1)",
                         tag, busy, serial_out);
                errors = errors + 1;
            end

            // Wait until Edge k (the first bit_tick after edge a)
            while (!tick) @(negedge clk);
            @(negedge clk); // Start bit begins

            // START BIT CHECK: serial_out must be 0 throughout the tick period
            for (cycle_k = 0; cycle_k < CYCLES_PER_TICK; cycle_k = cycle_k + 1) begin
                if (serial_out !== 1'b0 || busy !== 1'b1) begin
                    $display("  [FAIL] %0s: Start bit corrupted at cycle %0d: serial_out=%b, busy=%b",
                             tag, cycle_k, serial_out, busy);
                    errors = errors + 1;
                end
                if (cycle_k < CYCLES_PER_TICK - 1) @(negedge clk);
            end

            // DATA BITS CHECK: 8 bits, LSB-first
            for (b = 0; b < 8; b = b + 1) begin
                @(negedge clk); // Advance to next tick edge
                for (cycle_k = 0; cycle_k < CYCLES_PER_TICK; cycle_k = cycle_k + 1) begin
                    if (serial_out !== exp_word[b] || busy !== 1'b1) begin
                        $display("  [FAIL] %0s: Data bit w[%0d] error: got %b (exp %b)",
                                 tag, b, serial_out, exp_word[b]);
                        errors = errors + 1;
                    end
                    if (cycle_k < CYCLES_PER_TICK - 1) @(negedge clk);
                end
            end

            // STOP BIT CHECK: serial_out must be 1 throughout tick k+9
            @(negedge clk);
            for (cycle_k = 0; cycle_k < CYCLES_PER_TICK; cycle_k = cycle_k + 1) begin
                if (serial_out !== 1'b1 || busy !== 1'b1) begin
                    $display("  [FAIL] %0s: Stop bit error at cycle %0d: serial_out=%b, busy=%b",
                             tag, cycle_k, serial_out, busy);
                    errors = errors + 1;
                end
                if (cycle_k < CYCLES_PER_TICK - 1) @(negedge clk);
            end

            // COMPLETION CHECK (Edge k+10): busy=0 and done=1 for exactly one clock cycle
            @(negedge clk);
            if (busy !== 1'b0 || done !== 1'b1 || serial_out !== 1'b1) begin
                $display("  [FAIL] %0s: Completion edge mismatch: busy=%b (exp 0), done=%b (exp 1)",
                         tag, busy, done);
                errors = errors + 1;
            end

            // Cycle after completion: done must clear back to 0
            @(negedge clk);
            if (done !== 1'b0) begin
                $display("  [FAIL] %0s: done stayed HIGH for more than one cycle!", tag);
                errors = errors + 1;
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Main Verification Sequence
    // -------------------------------------------------------------------------
    initial begin
        $dumpfile("tb_protected_transmitter.vcd");
        $dumpvars(0, tb_protected_transmitter);

        $display("==================================================");
        $display("COL215 Lab 6b: Protected Transmitter Verification");
        $display("==================================================");

        // Power-on & Synchronous Reset
        reset      = 1'b1;
        start      = 1'b0;
        command    = 4'h0;
        error_mask = 8'h00;
        repeat (3) @(negedge clk);
        reset = 1'b0;
        @(negedge clk);

        // ---------------------------------------------------------------------
        // Test 1: Reset State Validation
        // ---------------------------------------------------------------------
        $display("Test 1: Checking post-reset idle values...");
        if (serial_out !== 1'b1 || busy !== 1'b0 || done !== 1'b0) begin
            $display("  [FAIL] Reset output mismatch: serial_out=%b (exp 1), busy=%b (exp 0), done=%b (exp 0)",
                     serial_out, busy, done);
            errors = errors + 1;
        end

        // ---------------------------------------------------------------------
        // Test 2: Tick Spacing, Width, and First Tick Timing
        // ---------------------------------------------------------------------
        $display("Test 2: Verifying tick generator period and width...");
        reset = 1'b1;
        @(negedge clk);
        reset = 1'b0; // First rising edge with reset=0 is Edge 1

        // Cycles ending before Edge CYCLES_PER_TICK must have tick = 0
        for (i = 1; i <= CYCLES_PER_TICK - 2; i = i + 1) begin
            @(negedge clk);
            if (tick !== 1'b0) begin
                $display("  [FAIL] tick asserted prematurely before edge %0d", CYCLES_PER_TICK);
                errors = errors + 1;
            end
        end

        // The cycle ending at Edge CYCLES_PER_TICK must have tick = 1
        @(negedge clk);
        if (tick !== 1'b1) begin
            $display("  [FAIL] First tick did not arrive in cycle ending at edge CYCLES_PER_TICK!");
            errors = errors + 1;
        end

        // The cycle following Edge CYCLES_PER_TICK must return to tick = 0
        @(negedge clk);
        if (tick !== 1'b0) begin
            $display("  [FAIL] tick pulse remained HIGH for more than one clock cycle!");
            errors = errors + 1;
        end

        // ---------------------------------------------------------------------
        // Test 3: All 16 Commands with Zero Error Mask
        // ---------------------------------------------------------------------
        $display("Test 3: Transmitting all 16 commands with error_mask = 0...");
        for (cmd_idx = 0; cmd_idx < 16; cmd_idx = cmd_idx + 1) begin
            send_and_verify_frame(cmd_idx[3:0], 8'h00, "Test 3: Command Loop");
        end

        // ---------------------------------------------------------------------
        // Test 4: Start Coinciding Exactly with a Tick
        // ---------------------------------------------------------------------
        $display("Test 4: Checking start coincident with bit_tick...");
        while (!tick) @(negedge clk);
        start      = 1'b1;
        command    = 4'hA;
        error_mask = 8'h00;
        @(negedge clk); // Edge a: both start and tick are sampled HIGH
        start      = 1'b0;

        // Line must remain 1: it must wait for the NEXT tick to begin START bit
        if (serial_out !== 1'b1 || busy !== 1'b1) begin
            $display("  [FAIL] Coincident start did not wait for next tick; serial_out=%b", serial_out);
            errors = errors + 1;
        end

        // Wait until next tick edge
        while (!tick) @(negedge clk);
        @(negedge clk); // Start bit begins here
        if (serial_out !== 1'b0) begin
            $display("  [FAIL] Start bit failed to begin on subsequent tick!");
            errors = errors + 1;
        end

        // Wait out the rest of the frame cleanly
        repeat (10 * CYCLES_PER_TICK) @(negedge clk);

        // ---------------------------------------------------------------------
        // Test 6: Mid-Frame Immunity to Command and Error Mask Changes
        // ---------------------------------------------------------------------
        $display("Test 6: Changing command and mask mid-frame...");
        command    = 4'h5;
        error_mask = 8'h00;
        @(negedge clk);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;

        // Advance into the DATA state
        while (!tick) @(negedge clk);
        repeat (CYCLES_PER_TICK + 2) @(negedge clk);

        // Change inputs mid-frame
        command    = 4'hF;
        error_mask = 8'hFF;
        #1;
        // Verify combinational monitors changed immediately
        if (channel_word !== (get_expected_codeword(4'hF) ^ 8'hFF)) begin
            $display("  [FAIL] Monitor outputs did not update immediately upon input change.");
            errors = errors + 1;
        end

        // Wait until completion
        while (!done) @(negedge clk);
        @(negedge clk);

        // ---------------------------------------------------------------------
        // Test 7: Ignoring Start While Busy & Chained Start at Done == 1
        // ---------------------------------------------------------------------
        $display("Test 7: Start while busy ignored & back-to-back chaining at done...");
        command    = 4'h2;
        error_mask = 8'h00;
        @(negedge clk);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;

        // Pulse start while busy
        repeat (3) @(negedge clk);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;

        // Wait until done asserts
        while (!done) @(negedge clk);

        // In the exact cycle where done == 1, assert a new start immediately
        command    = 4'hC;
        error_mask = 8'h00;
        start      = 1'b1;
        @(negedge clk); // Accepts new start
        start      = 1'b0;

        // Busy must stay 1 without returning to idle
        if (busy !== 1'b1) begin
            $display("  [FAIL] Immediate start at done was not accepted!");
            errors = errors + 1;
        end

        // Wait out the chained frame
        while (!done) @(negedge clk);
        @(negedge clk);

        // ---------------------------------------------------------------------
        // Test 9: Mid-Frame Reset Recovery
        // ---------------------------------------------------------------------
        $display("Test 9: Asserting reset during START, DATA, and STOP bits...");
        // 9a. Reset during START bit
        command = 4'h1;
        @(negedge clk); start = 1'b1; @(negedge clk); start = 1'b0;
        while (!tick) @(negedge clk);
        @(negedge clk); // In START bit
        reset = 1'b1;
        @(negedge clk);
        reset = 1'b0;
        @(negedge clk);
        if (serial_out !== 1'b1 || busy !== 1'b0 || done !== 1'b0) begin
            $display("  [FAIL] Reset during START bit did not return to idle immediately.");
            errors = errors + 1;
        end

        // 9b. Reset during DATA bit
        command = 4'h4;
        @(negedge clk); start = 1'b1; @(negedge clk); start = 1'b0;
        repeat (2 * CYCLES_PER_TICK + 2) @(negedge clk); // In DATA state
        reset = 1'b1;
        @(negedge clk);
        reset = 1'b0;
        @(negedge clk);
        if (serial_out !== 1'b1 || busy !== 1'b0 || done !== 1'b0) begin
            $display("  [FAIL] Reset during DATA bit did not return to idle immediately.");
            errors = errors + 1;
        end

        // 9c. Reset during STOP bit
        command = 4'h7;
        @(negedge clk); start = 1'b1; @(negedge clk); start = 1'b0;
        repeat (10 * CYCLES_PER_TICK) @(negedge clk); // In STOP state
        reset = 1'b1;
        @(negedge clk);
        reset = 1'b0;
        @(negedge clk);
        if (serial_out !== 1'b1 || busy !== 1'b0 || done !== 1'b0) begin
            $display("  [FAIL] Reset during STOP bit did not return to idle immediately.");
            errors = errors + 1;
        end

        // ---------------------------------------------------------------------
        // Test 10: Representative Zero, Single, and Double Bit Errors
        // ---------------------------------------------------------------------
        $display("Test 10: Verifying error masks (0, 1, and 2 bit errors)...");
        send_and_verify_frame(4'h3, 8'b0000_0000, "Test 10: 0-bit error");
        send_and_verify_frame(4'h3, 8'b0000_0001, "Test 10: 1-bit error (bit 0)");
        send_and_verify_frame(4'h3, 8'b0001_0000, "Test 10: 1-bit error (bit 4)");
        send_and_verify_frame(4'h3, 8'b0000_0011, "Test 10: 2-bit error (bits 0,1)");
        send_and_verify_frame(4'h3, 8'b1000_0001, "Test 10: 2-bit error (bits 0,7)");

        // ---------------------------------------------------------------------
        // Final Summary (Convention C7)
        // ---------------------------------------------------------------------
        $display("==================================================");
        if (errors === 0) begin
            $display("TEST RESULT: PASS");
        end else begin
            $display("TEST RESULT: FAIL (%0d errors encountered)", errors);
        end
        $display("==================================================");
        $finish;
    end

endmodule