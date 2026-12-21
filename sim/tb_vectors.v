`timescale 1ns / 1ps
// The 21 single-instruction vectors of the spec. Every vector checks the WHOLE architectural state
// (PC, SP, R1-R5, R7, all 256 DMEM words) against "initial state + only the listed changes".
module tb_vectors;
    reg         clk, rst, ce;
    wire [15:0] dbg_val, instr;
    wire [11:0] pc;

    metafas16_cpu #(.IMEM_INIT("prog.hex")) dut (
        .clk(clk), .rst(rst), .ce(ce), .dbg_sel(3'd0), .dbg_val(dbg_val), .pc(pc), .instr(instr)
    );
    always #5 clk = ~clk;

    reg [15:0] e_r [0:7];
    reg [15:0] e_sp;
    reg [11:0] e_pc;
    reg [15:0] e_m [0:255];
    reg [7:0]  imem_idx;
    integer errors, nvec, i;

    // ---- state helpers ----
    task set_dut_r;
        input integer n;
        input [15:0] v;
        begin
            case (n)
                1: dut.u_rf.r1 = v;
                2: dut.u_rf.r2 = v;
                3: dut.u_rf.r3 = v;
                4: dut.u_rf.r4 = v;
                5: dut.u_rf.r5 = v;
                7: dut.u_rf.r7 = v;
            endcase
        end
    endtask

    task begin_vec;                       // zero everything, place the instruction at pc0
        input [15:0] ins;
        input [11:0] pc0;
        begin
            for (i = 1; i <= 7; i = i + 1) begin set_dut_r(i, 16'h0000); e_r[i] = 16'h0000; end
            dut.u_sp.sp = 16'h0000; e_sp = 16'h0000;
            for (i = 0; i < 256; i = i + 1) begin dut.u_dmem.mem[i] = 16'h0000; e_m[i] = 16'h0000; end
            imem_idx = pc0[7:0];
            dut.u_imem.mem[imem_idx] = ins;
            dut.u_pc.pc = pc0;
            e_pc = pc0 + 12'd1;           // default: falls through
        end
    endtask

    task init_r;  input integer n; input [15:0] v; begin set_dut_r(n, v); e_r[n] = v; end endtask
    task init_sp; input [15:0] v; begin dut.u_sp.sp = v; e_sp = v; end endtask
    task init_m;  input [7:0] a; input [15:0] v; begin dut.u_dmem.mem[a] = v; e_m[a] = v; end endtask
    task exp_r;   input integer n; input [15:0] v; begin e_r[n] = v; end endtask
    task exp_sp;  input [15:0] v; begin e_sp = v; end endtask
    task exp_pc;  input [11:0] v; begin e_pc = v; end endtask
    task exp_m;   input [7:0] a; input [15:0] v; begin e_m[a] = v; end endtask

    task run_check;                       // execute one instruction, compare full state
        input integer num;
        input [8*20-1:0] name;
        integer bad;
        reg [15:0] got;
        begin
            @(posedge clk); #1;
            bad = 0;
            if (pc !== e_pc) begin bad = bad + 1; $display("  PC=%h expected %h", pc, e_pc); end
            if (dut.sp !== e_sp) begin bad = bad + 1; $display("  SP=%h expected %h", dut.sp, e_sp); end
            for (i = 1; i <= 7; i = i + 1) if (i != 6) begin
                case (i)
                    1: got = dut.u_rf.r1;
                    2: got = dut.u_rf.r2;
                    3: got = dut.u_rf.r3;
                    4: got = dut.u_rf.r4;
                    5: got = dut.u_rf.r5;
                    default: got = dut.u_rf.r7;
                endcase
                if (got !== e_r[i]) begin bad = bad + 1; $display("  R%0d=%h expected %h", i, got, e_r[i]); end
            end
            for (i = 0; i < 256; i = i + 1)
                if (dut.u_dmem.mem[i] !== e_m[i]) begin
                    bad = bad + 1; $display("  M[%h]=%h expected %h", i[7:0], dut.u_dmem.mem[i], e_m[i]);
                end
            nvec = nvec + 1;
            if (bad == 0) $display("vector %0d %0s: ok", num, name);
            else begin errors = errors + 1; $display("vector %0d %0s: FAIL", num, name); end
            dut.u_imem.mem[imem_idx] = 16'h0000;
        end
    endtask

    initial begin
        clk = 0; rst = 1; ce = 1; errors = 0; nvec = 0;
        for (i = 0; i < 256; i = i + 1) dut.u_imem.mem[i] = 16'h0000;
        repeat (2) @(posedge clk);
        #1 rst = 0;
        @(negedge clk);

        begin_vec(16'h0650, 12'h000); init_r(1, 16'h0005); init_r(2, 16'h0007);
        exp_r(3, 16'h000C); run_check(1, "ADD R3,R1,R2");
        begin_vec(16'h0651, 12'h000); init_r(1, 16'h0005); init_r(2, 16'h0007);
        exp_r(3, 16'hFFFE); run_check(2, "SUB R3,R1,R2");
        begin_vec(16'h0852, 12'h000); init_r(1, 16'h00F0); init_r(2, 16'h0F30);
        exp_r(4, 16'h0030); run_check(3, "AND R4,R1,R2");
        begin_vec(16'h0853, 12'h000); init_r(1, 16'h00F0); init_r(2, 16'h0F00);
        exp_r(4, 16'h0FF0); run_check(4, "OR R4,R1,R2");
        begin_vec(16'h0854, 12'h000); init_r(1, 16'hFF00); init_r(2, 16'h0FF0);
        exp_r(4, 16'hF0F0); run_check(5, "XOR R4,R1,R2");
        begin_vec(16'h0A55, 12'h000); init_r(1, 16'hFFFF); init_r(2, 16'h0001);
        exp_r(5, 16'h0001); run_check(6, "SLT R5,R1,R2");
        begin_vec(16'h045E, 12'h000); init_r(1, 16'h0001); init_r(3, 16'h0004);
        exp_r(2, 16'h0010); run_check(7, "SLL R2,R1,R3");
        begin_vec(16'h045F, 12'h000); init_r(1, 16'h8000); init_r(3, 16'h000F);
        exp_r(2, 16'h0001); run_check(8, "SRL R2,R1,R3");
        begin_vec(16'h14BF, 12'h000); init_r(2, 16'h000A);
        exp_r(2, 16'h0009); run_check(9, "ADDI R2,R2,-1");
        begin_vec(16'h2283, 12'h000); init_r(2, 16'h0010); init_m(8'h13, 16'hBEEF);
        exp_r(1, 16'hBEEF); run_check(10, "LW R1,3(R2)");
        begin_vec(16'h3200, 12'h000); init_r(1, 16'h0037);
        exp_m(8'h00, 16'h0037); run_check(11, "SW R1,0(R0)");
        begin_vec(16'h4202, 12'h010); init_r(1, 16'h0000);
        exp_pc(12'h013); run_check(12, "BEQ R1,R0,+2");
        begin_vec(16'h543D, 12'h004); init_r(2, 16'h0009);
        exp_pc(12'h002); run_check(13, "BNE R2,R0,-3");
        begin_vec(16'h6212, 12'h000); init_r(1, 16'h0034);
        exp_r(1, 16'h1234); run_check(14, "LUI R1,0x12");
        begin_vec(16'h7234, 12'h000); init_r(1, 16'hAB00);
        exp_r(1, 16'hAB34); run_check(15, "LLI R1,0x34");
        begin_vec(16'h8020, 12'h006);
        exp_pc(12'h020); run_check(16, "J 0x020");
        begin_vec(16'h9040, 12'h005);
        exp_r(7, 16'h0006); exp_pc(12'h040); run_check(17, "JAL 0x040");
        begin_vec(16'hA1C0, 12'h000); init_r(7, 16'h0006);
        exp_pc(12'h006); run_check(18, "JR R7");
        begin_vec(16'hBE00, 12'h000); init_r(7, 16'h0006);
        exp_sp(16'hFFFF); exp_m(8'hFF, 16'h0006); run_check(19, "PUSH R7");
        begin_vec(16'hCE00, 12'h000); init_sp(16'hFFFF); init_m(8'hFF, 16'h0006);
        exp_r(7, 16'h0006); exp_sp(16'h0000); run_check(20, "POP R7");
        begin_vec(16'hD03C, 12'h000);
        exp_sp(16'hFFFC); run_check(21, "ADDSP -4");

        $display("tb_vectors: %0d vectors, %0d failed", nvec, errors);
        if (errors == 0 && nvec == 21) $display("RESULT: PASS");
        else                           $display("RESULT: FAIL %0d vectors failed", errors);
        $finish;
    end
endmodule
