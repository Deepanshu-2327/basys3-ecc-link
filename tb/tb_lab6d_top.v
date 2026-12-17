`timescale 1ns / 1ps

module tb_lab6d;

    // Simulation parameters
    localparam integer TB_STABLE_CYCLES = 4;
    localparam integer TB_BIT_CYCLES    = 4;
    localparam integer TB_ANIM_CYCLES    = 1000;

    reg clk, btnC, btnU;
    reg [15:0] sw;

    wire [15:0] led;

    reg pass;

    // Count transmitter busy rising edges
    integer tx_count;
    reg prev_tx_busy;

    // ------------------------------------------------
    // DUT instantiation
    // ------------------------------------------------

    lab6d_top #(
        .STABLE_CYCLES(TB_STABLE_CYCLES),
        .BIT_CYCLES(TB_BIT_CYCLES),
        .ANIM_CYCLES(TB_ANIM_CYCLES)
    ) dut (
        .clk(clk),
        .btnC(btnC),
        .btnU(btnU),
        .sw(sw),
        .led(led)
    );

    // 100 MHz clock: 10 ns period
    always #5 clk = ~clk;

    // ------------------------------------------------
    // Monitor transmitter busy rising edges
    // LED11 = transmitter busy
    // ------------------------------------------------

    initial begin
        tx_count = 0;
        prev_tx_busy = 0;
    end

    always @(posedge clk) begin

        if ((led[11] === 1'b1) &&
            (prev_tx_busy === 1'b0)) begin

            tx_count = tx_count + 1;

        end

        prev_tx_busy = led[11];

    end

    // ------------------------------------------------
    // Global simulation timeout
    // ------------------------------------------------

    initial begin
        #500000;

        $display("FAIL: Simulation timeout");
        $finish;
    end

    // ------------------------------------------------
    // Task: Send a command using a normal button press
    // ------------------------------------------------

    task send_command;

        input [3:0] cmd;
        input [7:0] mask;

        integer old_count;

        begin

            old_count = tx_count;

            // Change switches at falling edge
            @(negedge clk);
            sw = {4'h0, mask, cmd};

            // Generate a button press
            @(negedge clk);
            btnC = 1'b1;

            // Hold long enough for debouncing
            repeat (8) @(negedge clk);

            // Release button
            btnC = 1'b0;

            // Wait until a transmission starts
            wait (tx_count > old_count);

            // Wait until transmitter becomes idle
            wait (led[11] === 1'b0);

            // Allow receiver and status registers to settle
            repeat (2*TB_BIT_CYCLES + 10)
                @(posedge clk);

            #1;

            // Exactly one transmission should have occurred
            if (tx_count != old_count + 1) begin

                $display(
                    "FAIL: Command %h generated %0d transmissions",
                    cmd, tx_count - old_count
                );

                pass = 0;

            end

        end

    endtask

    // ------------------------------------------------
    // Task: Test bouncing followed by a long button press
    // ------------------------------------------------

    task test_long_press;

        integer old_count;

        begin

            old_count = tx_count;

            // Select command ON, without transmission errors
            @(negedge clk);
            sw = {4'h0, 8'h00, 4'h1};

            // First short bounce
            @(negedge clk);
            btnC = 1'b1;

            @(negedge clk);
            btnC = 1'b0;

            // Keep button released
            repeat (4) @(negedge clk);

            // Second short bounce
            @(negedge clk);
            btnC = 1'b1;

            @(negedge clk);
            btnC = 1'b0;

            // Allow conditioner to settle
            repeat (8) @(negedge clk);

            // Short bounces must not generate a transmission
            if ((tx_count != old_count) ||
                (led[11] !== 1'b0)) begin

                $display(
                    "FAIL: Button bouncing generated a transmission"
                );

                pass = 0;

            end

            // Now perform one long press
            @(negedge clk);
            btnC = 1'b1;

            // Hold button for 120 clock cycles
            repeat (120) @(negedge clk);

            // Release button
            btnC = 1'b0;

            // Wait for transmission and debouncer to settle
            repeat (20) @(posedge clk);

            #1;

            // Exactly one frame must have been transmitted
            if (tx_count != old_count + 1) begin

                $display(
                    "FAIL: Long press generated %0d transmissions",
                    tx_count - old_count
                );

                pass = 0;

            end
            else begin

                $display(
                    "PASS: Long press generated exactly one transmission"
                );

            end

            if (led[11] !== 1'b0) begin

                $display("FAIL: Transmitter still busy after long press");
                pass = 0;

            end

        end

    endtask

    // ------------------------------------------------
    // Task: Wait for a particular LED animation pattern
    // ------------------------------------------------

    task wait_for_pattern;

        input [7:0] expected;

        integer waited;

        begin

            waited = 0;

            // Wait for at most one animation period + margin
            while ((led[7:0] !== expected) &&
                   (waited < TB_ANIM_CYCLES + 20)) begin

                @(posedge clk);
                waited = waited + 1;

            end

            #1;

            if (led[7:0] !== expected) begin

                $display(
                    "FAIL: Expected pattern %h, got %h",
                    expected, led[7:0]
                );

                pass = 0;

            end

        end

    endtask

    // ------------------------------------------------
    // Main test sequence
    // ------------------------------------------------

    initial begin

        // Initialize signals
        clk = 0;
        btnC = 0;
        btnU = 0;
        sw = 0;

        pass = 1;

        // --------------------------------------------
        // 1. Reset system
        // --------------------------------------------

        @(negedge clk);
        btnU = 1'b1;

        // Hold reset long enough for synchronization
        repeat (6) @(posedge clk);

        @(negedge clk);
        btnU = 1'b0;

        // Wait for reset to propagate
        repeat (6) @(posedge clk);

        #1;

        if ((led[7:0] !== 8'h00) ||
            (led[15:13] !== 3'b000) ||
            (led[11] !== 1'b0) ||
            (led[12] !== 1'b0)) begin

            $display("FAIL: Reset test failed");
            pass = 0;

        end
        else begin

            $display("PASS: Reset test");

        end

        // --------------------------------------------
        // 2. Long press + bounce test
        // Command 1: ON, no error
        // --------------------------------------------

        test_long_press();

        if ((led[7:0] !== 8'hFF) ||
            (led[15:13] !== 3'b001)) begin

            $display("FAIL: ON command with no error failed");
            pass = 0;

        end
        else begin

            $display("PASS: ON command, no error");

        end

        // --------------------------------------------
        // 3. ALTERNATE command, no error
        // --------------------------------------------

        send_command(4'h2, 8'h00);

        // Starting pattern must be AA
        if ((led[7:0] !== 8'hAA) ||
            (led[15:13] !== 3'b001)) begin

            $display("FAIL: ALTERNATE command initialization failed");
            pass = 0;

        end
        else begin

            $display("PASS: ALTERNATE command, no error");

        end

        // Verify ALTERNATE animation
        wait_for_pattern(8'h55);

        if (led[15:13] !== 3'b001) begin

            $display("FAIL: Status changed during animation");
            pass = 0;

        end
        else begin

            $display("PASS: ALTERNATE animation");

        end

        // --------------------------------------------
        // 4. CHASE command, single error
        // --------------------------------------------

        send_command(4'h3, 8'h01);

        // Corrected command must start CHASE
        if ((led[7:0] !== 8'b00000001) ||
            (led[15:13] !== 3'b010)) begin

            $display("FAIL: CHASE command with single error failed");
            pass = 0;

        end
        else begin

            $display("PASS: CHASE command, single error corrected");

        end

        // Wait for first CHASE rotation
        wait_for_pattern(8'b00000010);

        // --------------------------------------------
        // 5. OFF command with double error
        // CHASE must continue without restarting
        // --------------------------------------------

        send_command(4'h0, 8'h03);

        // Double error must be rejected.
        // Previous CHASE pattern must remain unchanged.
        if ((led[7:0] !== 8'b00000010) ||
            (led[15:13] !== 3'b100)) begin

            $display("FAIL: Double error rejection failed");
            pass = 0;

        end
        else begin

            $display("PASS: Double error rejected, CHASE preserved");

        end

        // Verify CHASE continues from 00000010 to 00000100
        wait_for_pattern(8'b00000100);

        if (led[15:13] !== 3'b100) begin

            $display("FAIL: Rejection status was not preserved");
            pass = 0;

        end

        // --------------------------------------------
        // 6. Unsupported command, no error
        // --------------------------------------------

        send_command(4'hA, 8'h00);

        // Unsupported command must not change the mode/pattern.
        // But the correctly received frame must set LED13.
        if ((led[7:0] !== 8'b00000100) ||
            (led[15:13] !== 3'b001)) begin

            $display("FAIL: Unsupported command test failed");
            pass = 0;

        end
        else begin

            $display("PASS: Unsupported command leaves mode unchanged");

        end

        // --------------------------------------------
        // 7. Recovery: OFF command, no error
        // --------------------------------------------

        send_command(4'h0, 8'h00);

        if ((led[7:0] !== 8'h00) ||
            (led[15:13] !== 3'b001)) begin

            $display("FAIL: OFF recovery test failed");
            pass = 0;

        end
        else begin

            $display("PASS: Recovery using OFF command");

        end

        // --------------------------------------------
        // 8. Check unused LEDs
        // --------------------------------------------

        if ((led[9] !== 1'b0) ||
            (led[8] !== 1'b0)) begin

            $display("FAIL: LED9 or LED8 is not LOW");
            pass = 0;

        end

        // --------------------------------------------
        // Final summary
        // --------------------------------------------

        $display("--------------------------------------");

        if (pass)
            $display("PASS: ALL LAB 6d TESTS SUCCESSFUL");
        else
            $display("FAIL: ONE OR MORE LAB 6d TESTS FAILED");

        $display("Total transmissions detected: %0d", tx_count);

        $display("--------------------------------------");

        $finish;

    end

endmodule