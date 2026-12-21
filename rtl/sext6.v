`default_nettype none
// 6-bit signed immediate -> 16 bits
module sext6 (
    input  wire [5:0]  imm6,
    output wire [15:0] y
);
    assign y = {{10{imm6[5]}}, imm6};
endmodule
`default_nettype wire
