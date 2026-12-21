`default_nettype none
module pc_reg (
    input  wire        clk,
    input  wire        rst,
    input  wire        ce,
    input  wire [11:0] pc_next,
    output reg  [11:0] pc
);
    always @(posedge clk)
        if (rst)     pc <= 12'd0;
        else if (ce) pc <= pc_next;
endmodule
`default_nettype wire
