`default_nettype none
module pc_select (
    input  wire       Branch,
    input  wire       BNE,
    input  wire       zero,
    input  wire       Jump,
    input  wire       JR,
    output wire [1:0] PCSrc
);
    assign PCSrc = JR ? 2'd3 :
                   Jump ? 2'd2 :
                   (Branch & (zero ^ BNE)) ? 2'd1 : 2'd0;
endmodule
`default_nettype wire
