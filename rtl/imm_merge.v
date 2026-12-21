`default_nettype none
// LUI keeps the low byte of rd, LLI keeps the high byte
module imm_merge (
    input  wire [7:0]  imm8,
    input  wire [15:0] rd2,
    input  wire        IsLUI,
    output wire [15:0] y
);
    assign y = IsLUI ? {imm8, rd2[7:0]} : {rd2[15:8], imm8};
endmodule
`default_nettype wire
