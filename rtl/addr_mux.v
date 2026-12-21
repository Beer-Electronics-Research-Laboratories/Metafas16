`default_nettype none
module addr_mux (
    input  wire [15:0] alu_y,
    input  wire [15:0] sp,
    input  wire [15:0] sp_next,
    input  wire [1:0]  AddrSel,
    output reg  [7:0]  daddr
);
    always @* begin
        case (AddrSel)
            2'd1:    daddr = sp[7:0];
            2'd2:    daddr = sp_next[7:0];
            default: daddr = alu_y[7:0];
        endcase
    end
endmodule
`default_nettype wire
