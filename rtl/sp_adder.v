`default_nettype none
// SP's own adder: SPDelta 0 = -1, 1 = +1, 2 = sext6
module sp_adder (
    input  wire [15:0] sp,
    input  wire [1:0]  SPDelta,
    input  wire [15:0] sext6,
    output reg  [15:0] sp_next
);
    always @* begin
        case (SPDelta)
            2'd0:    sp_next = sp + 16'hFFFF;
            2'd1:    sp_next = sp + 16'h0001;
            2'd2:    sp_next = sp + sext6;
            default: sp_next = sp;
        endcase
    end
endmodule
`default_nettype wire
