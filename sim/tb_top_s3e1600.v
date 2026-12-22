`timescale 1ns / 1ps
// Post-synthesis test of the board top level running programs/demo_counter.asm (R1 counts up).
// Built with DEBOUNCE_BITS=4 and SLOW_TICKS=6 so buttons and the slow clock take microseconds.
module tb_top_s3e1600;
    reg        clk50 = 1'b0;
    reg        south = 1'b0, west = 1'b0, east = 1'b0, north = 1'b0;
    reg  [3:0] sw = 4'd0;
    wire [7:0] led, seg;
    wire       dig1, dig2;

    top_s3e1600 dut (.CLK_50MHZ(clk50), .BTN_SOUTH(south), .BTN_WEST(west), .BTN_EAST(east),
                     .BTN_NORTH(north), .SW(sw), .LED(led),
                     .seven_seg(seg), .digit_1(dig1), .digit_2(dig2));
    always #10 clk50 = ~clk50;

    integer errors = 0, i;
    reg [7:0] r1_before, r1_now, pc_now;

    task press_south; begin south = 1; #1500; south = 0; #1500; end endtask
    task press_west;  begin west  = 1; #1500; west  = 0; #1500; end endtask
    task press_east;  begin east  = 1; #1500; east  = 0; #1500; end endtask
    task press_north; begin north = 1; #1500; north = 0; #1500; end endtask

    task expect_led;                      // read through the switches, like on the board
        input [3:0] sel;
        input [7:0] want;
        input [255:0] what;
        begin
            sw = sel; #200;
            if (led !== want) begin
                errors = errors + 1;
                $display("FAIL %0s: SW=%b LED=%h expected %h", what, sel, led, want);
            end
        end
    endtask

    initial begin
        #200_000;                         // DCM lock
        press_south;                      // reset: CPU halted, slow mode
        expect_led(4'b0000, 8'h00, "PC after reset");

        // single-step: ADDI, J, ADDI, J, ADDI, J  -> R1 = 3, PC back at 0
        for (i = 0; i < 6; i = i + 1) press_east;
        expect_led(4'b0001, 8'h03, "R1 after 6 steps");
        expect_led(4'b0000, 8'h00, "PC after 6 steps");
        press_east;                       // 7th instruction: ADDI -> R1 = 4, PC = 1
        expect_led(4'b0001, 8'h04, "R1 after 7 steps");
        expect_led(4'b0000, 8'h01, "PC after 7 steps");
        expect_led(4'b1001, 8'h00, "R1 high byte");

        // 7-segment display shows R1 (= 0x0004): low digit 4, high digit 0, one digit enabled at a time
        sw = 4'b0000; #200;
        wait (dig1 === 1'b1 && dig2 === 1'b0); #100;
        if (seg !== 8'b01100110) begin errors = errors + 1; $display("FAIL 7seg low digit: %b, expected 4", seg); end
        wait (dig1 === 1'b0 && dig2 === 1'b1); #100;
        if (seg !== 8'b00111111) begin errors = errors + 1; $display("FAIL 7seg high digit: %b, expected 0", seg); end
        sw = 4'b1000; #200;               // SW3 = 1 shows the high byte of R1 (0x00)
        wait (dig1 === 1'b1 && dig2 === 1'b0); #100;
        if (seg !== 8'b00111111) begin errors = errors + 1; $display("FAIL 7seg high-byte mode: %b, expected 0", seg); end
        sw = 4'b0000;

        // east is ignored while running; fast run, then halt
        r1_before = 8'h04;
        press_north;                      // fast
        press_west;                       // run
        #10_000;
        press_west;                       // halt
        sw = 4'b0001; #200; r1_now = led;
        sw = 4'b0000; #200; pc_now = led;
        if (r1_now < 8'd40 || r1_now > 8'd240) begin
            errors = errors + 1; $display("FAIL fast run: R1=%0d out of range", r1_now);
        end
        if (pc_now > 8'd1) begin
            errors = errors + 1; $display("FAIL fast run: PC=%0d, expected 0 or 1", pc_now);
        end
        // halted again: R1 must not move
        r1_before = r1_now; #5_000;
        sw = 4'b0001; #200;
        if (led !== r1_before) begin errors = errors + 1; $display("FAIL halt: R1 moved %h -> %h", r1_before, led); end

        // slow run (6 clocks per instruction): few increments in the same time
        press_north;                      // back to slow
        r1_before = led; press_west; #5_000; press_west;
        sw = 4'b0001; #200; r1_now = led;
        if (r1_now == r1_before || (r1_now - r1_before) > 8'd30) begin
            errors = errors + 1; $display("FAIL slow run: R1 %0d -> %0d", r1_before, r1_now);
        end

        // reset returns PC to 0 and leaves the CPU halted
        press_south;
        expect_led(4'b0000, 8'h00, "PC after second reset");
        r1_before = 8'h00; sw = 4'b0001; #200; r1_before = led;
        #5_000; sw = 4'b0001; #200;
        if (led !== r1_before) begin errors = errors + 1; $display("FAIL after reset the CPU kept running"); end

        if (errors == 0) $display("RESULT: PASS");
        else             $display("RESULT: FAIL %0d checks failed", errors);
        $finish;
    end
endmodule
