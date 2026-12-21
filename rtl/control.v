`default_nettype none
// Main decoder: one case on the opcode, safe defaults (reserved opcodes 0xE/0xF act as NOP)
module control (
    input  wire [3:0] op,
    output reg        RegWrite,
    output reg        Reg2Sel,
    output reg        JAL,
    output reg        IsPOP,
    output reg        ALUSrc,
    output reg [2:0]  ALUOp,
    output reg        MemWrite,
    output reg [1:0]  AddrSel,
    output reg [1:0]  WBSel,
    output reg        IsLUI,
    output reg        SPWrite,
    output reg [1:0]  SPDelta,
    output reg        Branch,
    output reg        BNE,
    output reg        Jump,
    output reg        JR
);
    localparam ALU_ADD = 3'b000, ALU_SUB = 3'b001;

    always @* begin
        RegWrite = 1'b0;  Reg2Sel = 1'b1;  JAL = 1'b0;     IsPOP = 1'b0;
        ALUSrc   = 1'b0;  ALUOp   = ALU_ADD; MemWrite = 1'b0;
        AddrSel  = 2'd0;  WBSel   = 2'd0;  IsLUI = 1'b0;
        SPWrite  = 1'b0;  SPDelta = 2'd0;
        Branch   = 1'b0;  BNE     = 1'b0;  Jump  = 1'b0;     JR = 1'b0;
        case (op)
            4'h0: begin RegWrite = 1'b1; Reg2Sel = 1'b0; end                    // R-type
            4'h1: begin RegWrite = 1'b1; ALUSrc = 1'b1; end                     // ADDI
            4'h2: begin RegWrite = 1'b1; ALUSrc = 1'b1; WBSel = 2'd1; end       // LW
            4'h3: begin ALUSrc = 1'b1; MemWrite = 1'b1; end                     // SW
            4'h4: begin ALUOp = ALU_SUB; Branch = 1'b1; end                     // BEQ
            4'h5: begin ALUOp = ALU_SUB; Branch = 1'b1; BNE = 1'b1; end         // BNE
            4'h6: begin RegWrite = 1'b1; WBSel = 2'd3; IsLUI = 1'b1; end        // LUI
            4'h7: begin RegWrite = 1'b1; WBSel = 2'd3; end                      // LLI
            4'h8: begin Jump = 1'b1; end                                        // J
            4'h9: begin RegWrite = 1'b1; JAL = 1'b1; WBSel = 2'd2; Jump = 1'b1; end // JAL
            4'hA: begin JR = 1'b1; end                                          // JR
            4'hB: begin MemWrite = 1'b1; AddrSel = 2'd2; SPWrite = 1'b1; end    // PUSH
            4'hC: begin RegWrite = 1'b1; IsPOP = 1'b1; AddrSel = 2'd1; WBSel = 2'd1;
                        SPWrite = 1'b1; SPDelta = 2'd1; end                     // POP
            4'hD: begin SPWrite = 1'b1; SPDelta = 2'd2; end                     // ADDSP
            default: ;                                                          // 0xE-0xF: NOP
        endcase
    end
endmodule
`default_nettype wire
