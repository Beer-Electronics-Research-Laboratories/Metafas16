`default_nettype none
// Stack pointer, outside the register file
module sp_reg (
    input  wire        clk,
    input  wire        rst,
    input  wire        ce,
    input  wire        SPWrite,
    input  wire [15:0] sp_next,
    output reg  [15:0] sp
);
    always @(posedge clk)
        if (rst)                 sp <= 16'h0000;
        else if (ce && SPWrite)  sp <= sp_next;
endmodule
`default_nettype wire
