`default_nettype none
// 256 x 16 data RAM: distributed, asynchronous read, synchronous write
module dmem (
    input  wire        clk,
    input  wire        ce,
    input  wire        MemWrite,
    input  wire [7:0]  daddr,
    input  wire [15:0] wdata,
    output wire [15:0] rdata
);
    (* ram_style = "distributed" *) reg [15:0] mem [0:255];
    always @(posedge clk)
        if (ce && MemWrite) mem[daddr] <= wdata;
    assign rdata = mem[daddr];
endmodule
`default_nettype wire
