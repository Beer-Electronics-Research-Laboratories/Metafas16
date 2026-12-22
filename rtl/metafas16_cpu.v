`default_nettype none
// Metafas16: 16-bit single-cycle Harvard CPU. Every instruction completes in one ce-qualified clock.
module metafas16_cpu #(
    parameter IMEM_INIT = "imem.hex"
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        ce,
    input  wire [2:0]  dbg_sel,
    output wire [15:0] dbg_val,
    output wire [15:0] r1,
    output wire [11:0] pc,
    output wire [15:0] instr
);
    // ---- decode ----
    wire [3:0] op = instr[15:12];
    wire RegWrite, Reg2Sel, JAL, IsPOP, ALUSrc, MemWrite, IsLUI, SPWrite, Branch, BNE, Jump, JR;
    wire [2:0] ALUOp;
    wire [1:0] AddrSel, WBSel, SPDelta;

    control u_ctl (
        .op(op), .RegWrite(RegWrite), .Reg2Sel(Reg2Sel), .JAL(JAL), .IsPOP(IsPOP),
        .ALUSrc(ALUSrc), .ALUOp(ALUOp), .MemWrite(MemWrite), .AddrSel(AddrSel),
        .WBSel(WBSel), .IsLUI(IsLUI), .SPWrite(SPWrite), .SPDelta(SPDelta),
        .Branch(Branch), .BNE(BNE), .Jump(Jump), .JR(JR)
    );

    wire [2:0] ra1 = instr[8:6];
    wire [2:0] ra2 = Reg2Sel ? instr[11:9] : instr[5:3];
    wire [2:0] wa  = JAL ? 3'd7 : instr[11:9];

    // ---- fetch ----
    wire [11:0] pc_next;
    pc_reg u_pc (.clk(clk), .rst(rst), .ce(ce), .pc_next(pc_next), .pc(pc));
    imem #(.INIT_FILE(IMEM_INIT)) u_imem (.pc(pc[7:0]), .instr(instr));

    // reset suppresses architectural side effects: nothing but PC and SP may change while rst is high
    wire ce_run = ce & ~rst;

    // ---- register file, stack pointer ----
    wire [15:0] sp, sp_next, rd1, rd2, rd3, wb_data, imm_s;
    wire        rf_we;
    write_guard u_wg (.RegWrite(RegWrite), .WA(wa), .JAL(JAL), .IsPOP(IsPOP), .rf_we(rf_we));
    regfile u_rf (
        .clk(clk), .ce(ce_run), .rf_we(rf_we), .RA1(ra1), .RA2(ra2), .RA3(dbg_sel),
        .WA(wa), .WD(wb_data), .sp(sp), .RD1(rd1), .RD2(rd2), .RD3(rd3), .r1_out(r1)
    );
    sext6 u_sx (.imm6(instr[5:0]), .y(imm_s));
    sp_adder u_spadd (.sp(sp), .SPDelta(SPDelta), .sext6(imm_s), .sp_next(sp_next));
    sp_reg u_sp (.clk(clk), .rst(rst), .ce(ce), .SPWrite(SPWrite), .sp_next(sp_next), .sp(sp));

    // ---- execute ----
    wire [2:0]  alu_f;
    wire [15:0] alu_b = ALUSrc ? imm_s : rd2;
    wire [15:0] alu_y;
    wire        zero;
    alu_ctl u_actl (.op(op), .funct(instr[2:0]), .ALUOp(ALUOp), .alu_f(alu_f));
    alu u_alu (.A(rd1), .B(alu_b), .alu_f(alu_f), .alu_y(alu_y), .zero(zero));

    // ---- memory, write-back ----
    wire [7:0]  daddr;
    wire [15:0] rdata, merged;
    addr_mux u_am (.alu_y(alu_y), .sp(sp), .sp_next(sp_next), .AddrSel(AddrSel), .daddr(daddr));
    dmem u_dmem (.clk(clk), .ce(ce_run), .MemWrite(MemWrite), .daddr(daddr), .wdata(rd2), .rdata(rdata));
    imm_merge u_im (.imm8(instr[7:0]), .rd2(rd2), .IsLUI(IsLUI), .y(merged));

    wire [11:0] pc_plus1 = pc + 12'd1;
    wb_mux u_wb (.alu_y(alu_y), .rdata(rdata), .pc_link({4'b0000, pc_plus1}),
                 .imm_merge(merged), .WBSel(WBSel), .wb_data(wb_data));

    // ---- next PC ----
    wire [11:0] br_tgt = pc_plus1 + imm_s[11:0];
    wire [1:0]  PCSrc;
    pc_select u_pcs (.Branch(Branch), .BNE(BNE), .zero(zero), .Jump(Jump), .JR(JR), .PCSrc(PCSrc));
    pc_mux u_pcm (.pc_plus1(pc_plus1), .br_tgt(br_tgt), .imm12(instr[11:0]), .rd1(rd1[11:0]),
                  .PCSrc(PCSrc), .pc_next(pc_next));

    // ---- debug read path: 0 = PC, 1-7 = registers (6 = SP) ----
    assign dbg_val = (dbg_sel == 3'd0) ? {4'b0000, pc} : rd3;
endmodule
`default_nettype wire
