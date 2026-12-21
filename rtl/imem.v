`default_nettype none
// 256 x 16 instruction ROM, asynchronous read, initialised from a hex file
module imem #(
    parameter INIT_FILE = "imem.hex"
) (
    input  wire [7:0]  pc,
    output wire [15:0] instr
);
    (* ram_style = "distributed" *) reg [15:0] mem [0:255];
    initial $readmemh(INIT_FILE, mem);
    assign instr = mem[pc];
endmodule
`default_nettype wire
