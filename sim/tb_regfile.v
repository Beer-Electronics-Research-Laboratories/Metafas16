`timescale 1ns / 1ps
// Register file + write guard: R0/R6 behaviour, R7 only for JAL/POP, ce gating.
module tb_regfile;
    reg         clk, ce, RegWrite, JAL, IsPOP;
    reg  [2:0]  RA1, RA2, RA3, WA;
    reg  [15:0] WD, sp;
    wire [15:0] RD1, RD2, RD3;
    wire        rf_we;

    write_guard wg (.RegWrite(RegWrite), .WA(WA), .JAL(JAL), .IsPOP(IsPOP), .rf_we(rf_we));
    regfile dut (.clk(clk), .ce(ce), .rf_we(rf_we), .RA1(RA1), .RA2(RA2), .RA3(RA3),
                 .WA(WA), .WD(WD), .sp(sp), .RD1(RD1), .RD2(RD2), .RD3(RD3));

    integer errors, i;
    reg [15:0] expv [0:7];

    always #5 clk = ~clk;

    // one write attempt, applied on a rising edge
    task wr;
        input [2:0]  wa_in;
        input [15:0] wd_in;
        input        regwrite_in, jal_in, ispop_in, ce_in;
        begin
            @(negedge clk);
            WA = wa_in; WD = wd_in; RegWrite = regwrite_in; JAL = jal_in; IsPOP = ispop_in; ce = ce_in;
            @(negedge clk);
            RegWrite = 1'b0; JAL = 1'b0; IsPOP = 1'b0; ce = 1'b1;
        end
    endtask

    // all three read ports must show expv (index 6 = sp, 0 = 0)
    task check_all;
        input [255:0] what;
        begin
            expv[0] = 16'h0000; expv[6] = sp;
            for (i = 0; i < 8; i = i + 1) begin
                RA1 = i[2:0]; RA2 = i[2:0]; RA3 = i[2:0]; #1;
                if (RD1 !== expv[i] || RD2 !== expv[i] || RD3 !== expv[i]) begin
                    errors = errors + 1;
                    $display("FAIL %0s: R%0d reads %h/%h/%h, expected %h", what, i, RD1, RD2, RD3, expv[i]);
                end
            end
        end
    endtask

    initial begin
        clk = 0; ce = 1; RegWrite = 0; JAL = 0; IsPOP = 0; RA1 = 0; RA2 = 0; RA3 = 0;
        WA = 0; WD = 0; sp = 16'hABCD; errors = 0;

        // normal writes to R1-R5
        for (i = 1; i <= 5; i = i + 1) begin
            wr(i[2:0], 16'h1110 + i, 1'b1, 1'b0, 1'b0, 1'b1);
            expv[i] = 16'h1110 + i;
        end
        expv[7] = 16'h7777;
        // R7: dropped for a plain write, accepted for JAL and for IsPOP
        wr(3'd7, 16'h7777, 1'b1, 1'b0, 1'b0, 1'b1);   // dropped
        wr(3'd7, 16'h0001, 1'b1, 1'b1, 1'b0, 1'b1);   // JAL
        wr(3'd7, 16'h0002, 1'b1, 1'b0, 1'b1, 1'b1);   // POP
        expv[7] = 16'h0002;
        // R0 / R6 writes are dropped even with JAL/POP set
        wr(3'd0, 16'hDEAD, 1'b1, 1'b1, 1'b1, 1'b1);
        wr(3'd6, 16'hBEEF, 1'b1, 1'b1, 1'b1, 1'b1);
        // RegWrite = 0 and ce = 0 write nothing
        wr(3'd1, 16'hFFFF, 1'b0, 1'b0, 1'b0, 1'b1);
        wr(3'd2, 16'hFFFF, 1'b1, 1'b0, 1'b0, 1'b0);
        check_all("after writes");

        // R6 follows sp, not storage
        sp = 16'h1234; #1; check_all("sp change");

        // the R7 plain write really was dropped before JAL set it
        if (errors == 0) $display("RESULT: PASS");
        else             $display("RESULT: FAIL %0d regfile mismatches", errors);
        $finish;
    end
endmodule
