`timescale 1ns / 1ps
// Program runner. Loads prog.hex (via IMEM_INIT) and optional dmem.hex, resets, runs until HALT
// (PC unchanged after an instruction) or +CYCLES=N instructions, then writes state.txt in the
// format shared with the C model: PC, SP, R1-R5, R7, then 256 "M[xx]=xxxx" lines.
module tb_cpu;
    reg         clk, rst, ce;
    reg  [2:0]  dbg_sel;
    wire [15:0] dbg_val, instr;
    wire [11:0] pc;

    metafas16_cpu #(.IMEM_INIT("prog.hex")) dut (
        .clk(clk), .rst(rst), .ce(ce), .dbg_sel(dbg_sel),
        .dbg_val(dbg_val), .pc(pc), .instr(instr)
    );

    always #5 clk = ~clk;

    integer maxc, cycles, fh, i;
    reg [7:0]  k;
    reg [11:0] prev_pc;
    reg        halted, bad;

    initial begin
        clk = 0; rst = 1; ce = 1; dbg_sel = 0;
        if (!$value$plusargs("CYCLES=%d", maxc)) maxc = 100000;

        // known power-up state (the C model starts from zeros)
        dut.u_rf.r1 = 0; dut.u_rf.r2 = 0; dut.u_rf.r3 = 0;
        dut.u_rf.r4 = 0; dut.u_rf.r5 = 0; dut.u_rf.r7 = 0;
        for (i = 0; i < 256; i = i + 1) dut.u_dmem.mem[i] = 16'h0000;
        fh = $fopen("dmem.hex", "r");
        if (fh != 0) begin
            $fclose(fh);
            $readmemh("dmem.hex", dut.u_dmem.mem);
        end

        repeat (2) @(posedge clk);
        #1 rst = 0;

        halted = 0; cycles = 0;
        while (!halted && cycles < maxc) begin
            prev_pc = pc;
            @(posedge clk); #1;
            cycles = cycles + 1;
            if (pc === prev_pc) halted = 1;
        end

        fh = $fopen("state.txt", "w");
        $fdisplay(fh, "PC=%h", pc);
        $fdisplay(fh, "SP=%h", dut.sp);
        $fdisplay(fh, "R1=%h", dut.u_rf.r1);
        $fdisplay(fh, "R2=%h", dut.u_rf.r2);
        $fdisplay(fh, "R3=%h", dut.u_rf.r3);
        $fdisplay(fh, "R4=%h", dut.u_rf.r4);
        $fdisplay(fh, "R5=%h", dut.u_rf.r5);
        $fdisplay(fh, "R7=%h", dut.u_rf.r7);
        for (i = 0; i < 256; i = i + 1) begin
            k = i;
            $fdisplay(fh, "M[%h]=%h", k, dut.u_dmem.mem[k]);
        end
        $fclose(fh);

        bad = ^{pc, dut.sp, dut.u_rf.r1, dut.u_rf.r2, dut.u_rf.r3, dut.u_rf.r4, dut.u_rf.r5, dut.u_rf.r7} === 1'bx;
        $display("tb_cpu: %0d instructions, %s, PC=%h", cycles, halted ? "halted" : "cycle limit", pc);
        if (bad) $display("RESULT: FAIL X/Z in architectural state");
        else     $display("RESULT: PASS");
        $finish;
    end
endmodule
