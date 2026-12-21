`default_nettype none
module alu_ctl (
    input  wire [3:0] op,
    input  wire [2:0] funct,
    input  wire [2:0] ALUOp,
    output wire [2:0] alu_f
);
    assign alu_f = (op == 4'h0) ? funct : ALUOp;
endmodule
`default_nettype wire
