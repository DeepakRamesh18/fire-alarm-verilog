`timescale 1ns/1ps

// Self-checking testbench for fire_alarm (V2: with silence and the event counter).

module fire_alarm_tb;

    reg  clk, rst, smoke_sensor, rst_btn, silence_btn;
    wire siren;
    wire [7:0] alarm_count;

    fire_alarm #(.SMOKE_TICKS(3), .SILENCE_TIME(4)) DUT (
        .clk(clk), .rst(rst), .smoke_sensor(smoke_sensor), .rst_btn(rst_btn),
        .silence_btn(silence_btn), .siren(siren), .alarm_count(alarm_count)
    );

    initial begin clk = 0; forever #1 clk = ~clk; end

    integer fails;

    // hold the inputs for n ticks (driven on the falling edge, so no race with the clock)
    task hold(input s, input r, input sil, input integer n);
        begin
            smoke_sensor = s; rst_btn = r; silence_btn = sil;
            repeat (n) @(negedge clk);
        end
    endtask

    task check(input expected, input [1023:0] what);
        begin
            if (siren !== expected) begin
                $display("FAIL: %0s (siren=%b, expected %b)", what, siren, expected);
                fails = fails + 1;
            end
            else
                $display("PASS: %0s", what);
        end
    endtask

    // press silence for one tick, then count how many ticks the siren stays off
    integer quiet_ticks;
    task silence_and_measure;
        begin
            hold(1, 0, 1, 1);                 // a one-tick press, smoke still present
            hold(1, 0, 0, 1);
            quiet_ticks = 0;
            while (siren == 0 && quiet_ticks < 50) begin
                quiet_ticks = quiet_ticks + 1;
                hold(1, 0, 0, 1);
            end
        end
    endtask

    integer first_quiet;

    initial begin
        fails = 0;
        rst = 1; smoke_sensor = 0; rst_btn = 0; silence_btn = 0;
        #3; rst = 0;
        hold(0, 0, 0, 3);
        check(0, "quiet at start");

        // ---- V1 behavior still works ----
        hold(1, 0, 0, 2); hold(0, 0, 0, 3);
        check(0, "a 2-tick blip is ignored");

        hold(1, 0, 0, 6);
        check(1, "steady smoke sounds the alarm");

        hold(0, 0, 0, 6);
        check(1, "siren stays on after the smoke clears (latched)");

        hold(1, 1, 0, 4);
        check(1, "reset pressed while smoke is present is ignored");

        // ---- silence ----
        hold(1, 0, 0, 2);
        hold(1, 0, 1, 1);
        hold(1, 0, 0, 1);
        check(0, "silence press mutes the siren");

        // the siren re-sounds after the delay, with the smoke still present
        hold(1, 0, 0, 8);
        check(1, "the siren re-sounds after the silence delay");

        // silence pressed in the quiet state does nothing
        hold(0, 1, 0, 2); hold(0, 0, 0, 3);
        check(0, "reset after the smoke clears silences the alarm");
        hold(0, 0, 1, 2); hold(0, 0, 0, 3);
        check(0, "silence pressed in the quiet state does nothing");

        // ---- the delay is the same length every time ----
        hold(1, 0, 0, 6);
        silence_and_measure;
        first_quiet = quiet_ticks;
        $display("INFO: first silence lasted %0d ticks", first_quiet);

        // reset while silenced (smoke cleared), then silence again: same delay
        hold(1, 0, 0, 2);
        hold(1, 0, 1, 1);                    // alarm is sounding again, silence it
        hold(1, 0, 0, 2);                    // timer is partway through
        hold(0, 1, 0, 1);                    // smoke gone + reset while silenced
        hold(0, 0, 0, 3);
        check(0, "reset while silenced returns to quiet");
        hold(1, 0, 0, 6);
        silence_and_measure;
        if (quiet_ticks !== first_quiet) begin
            $display("FAIL: silence after an interrupted one lasted %0d ticks, expected %0d", quiet_ticks, first_quiet);
            fails = fails + 1;
        end
        else
            $display("PASS: a silence after an interrupted one lasts the same %0d ticks", quiet_ticks);

        // ---- event counter ----
        // real alarms started: 1 (the first fire, which stays one alarm through the
        // latch, the ignored reset, and the silence and re-sound), 2 (the fire before
        // the first timing measurement), 3 (the fire after the interrupted silence).
        if (alarm_count !== 3) begin
            $display("FAIL: alarm_count = %0d, expected 3 (re-sounding is not a new event)", alarm_count);
            fails = fails + 1;
        end
        else
            $display("PASS: alarm_count = %0d (one per alarm, re-sounds not counted)", alarm_count);

        if (fails == 0) $display("ALL TESTS PASSED");
        else            $display("%0d TEST(S) FAILED", fails);
        $finish;
    end

endmodule
