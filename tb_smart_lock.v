`timescale 1ms/1us
module tb_smart_lock;
    reg clk = 0, rst_n = 0, key_valid = 0;
    reg [3:0] key = 0;
    wire unlock, granted, alarm, locked_out;
    wire [2:0] digit_count;
    integer errors = 0;

    // short timers so the waveform stays readable
    smart_lock #(.UNLOCK_CYCLES(8), .LOCKOUT_CYCLES(20)) dut (
        .clk(clk), .rst_n(rst_n), .key_valid(key_valid), .key(key),
        .unlock(unlock), .granted(granted), .alarm(alarm),
        .locked_out(locked_out), .digit_count(digit_count));

    always #0.5 clk = ~clk;

    task press(input [3:0] k);
        begin
            @(negedge clk); key = k; key_valid = 1;
            @(negedge clk); key_valid = 0;
        end
    endtask

    task enter(input [15:0] p);
        begin
            press(p[15:12]); press(p[11:8]); press(p[7:4]); press(p[3:0]);
            @(negedge clk);   // let S_CHECK finish
        end
    endtask

    // expected = {unlock, granted, alarm, locked_out}
    task check(input [3:0] expected, input [399:0] name);
        begin
            if ({unlock, granted, alarm, locked_out} !== expected) begin
                errors = errors + 1;
                $display("FAIL: %0s got %b expected %b", name,
                         {unlock, granted, alarm, locked_out}, expected);
            end else $display("PASS: %0s", name);
        end
    endtask

    task rest(input integer n); repeat (n) @(negedge clk); endtask

    initial begin
        $dumpfile("dump.vcd"); $dumpvars(0, tb_smart_lock);
        rest(2); rst_n = 1;
        check(4'b0000, "idle after reset");

        enter(16'h1234); check(4'b1100, "correct PIN unlocks");
        rest(10);        check(4'b0000, "relocks after timer");

        enter(16'h2345); check(4'b0110, "decoy: granted, stays locked, alarm");
        rest(10);

        press(1); press(2); press(4'hB);
        enter(16'h1234); check(4'b1100, "clear discards partial entry");
        rest(10);

        enter(16'h9999); check(4'b0000, "first wrong PIN");
        enter(16'h9999); check(4'b0011, "second wrong PIN locks out");
        enter(16'h1234); check(4'b0011, "keys ignored during lockout");
        rest(25);        check(4'b0000, "lockout ends");

        enter(16'h9999);
        enter(16'h1234); rest(10);
        enter(16'h9999); check(4'b0000, "success resets fail count");
        enter(16'h1234); rest(10);

        press(4'hA); enter(16'h1234); enter(16'h5678);
        enter(16'h1234); check(4'b0000, "old PIN rejected after change");
        enter(16'h5678); check(4'b1100, "new PIN works");
        rest(10);

        press(4'hA); enter(16'h0000);   // wrong current PIN
        enter(16'h5678); check(4'b1100, "change refused without current PIN");
        rest(10);

        press(4'hA); enter(16'h5678); enter(16'h2345);
        enter(16'h5678); check(4'b1100, "decoy cannot become the PIN");
        rest(10);

        if (errors == 0) $display("ALL TESTS PASSED");
        else $display("%0d TEST(S) FAILED", errors);
        $finish;
    end
endmodule
