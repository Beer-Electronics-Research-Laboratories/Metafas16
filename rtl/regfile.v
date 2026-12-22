`default_nettype none
// Flip-flops for R1-R5 and R7. Index 0 reads 0, index 6 reads SP.
// RA3/RD3 is the debug read path, independent of RA1/RA2.
module regfile (
    input  wire        clk,
    input  wire        ce,
    input  wire        rf_we,
    input  wire [2:0]  RA1,
    input  wire [2:0]  RA2,
    input  wire [2:0]  RA3,
    input  wire [2:0]  WA,
    input  wire [15:0] WD,
    input  wire [15:0] sp,
    output reg  [15:0] RD1,
    output reg  [15:0] RD2,
    output reg  [15:0] RD3,
    output wire [15:0] r1_out        // R1 always visible (board 7-segment display)
);
    reg [15:0] r1, r2, r3, r4, r5, r7;
    assign r1_out = r1;

    always @(posedge clk)
        if (ce && rf_we)
            case (WA)
                3'd1: r1 <= WD;
                3'd2: r2 <= WD;
                3'd3: r3 <= WD;
                3'd4: r4 <= WD;
                3'd5: r5 <= WD;
                3'd7: r7 <= WD;
                default: ;
            endcase

    always @* begin
        case (RA1)
            3'd0: RD1 = 16'd0;
            3'd1: RD1 = r1;
            3'd2: RD1 = r2;
            3'd3: RD1 = r3;
            3'd4: RD1 = r4;
            3'd5: RD1 = r5;
            3'd6: RD1 = sp;
            default: RD1 = r7;
        endcase
        case (RA2)
            3'd0: RD2 = 16'd0;
            3'd1: RD2 = r1;
            3'd2: RD2 = r2;
            3'd3: RD2 = r3;
            3'd4: RD2 = r4;
            3'd5: RD2 = r5;
            3'd6: RD2 = sp;
            default: RD2 = r7;
        endcase
        case (RA3)
            3'd0: RD3 = 16'd0;
            3'd1: RD3 = r1;
            3'd2: RD3 = r2;
            3'd3: RD3 = r3;
            3'd4: RD3 = r4;
            3'd5: RD3 = r5;
            3'd6: RD3 = sp;
            default: RD3 = r7;
        endcase
    end
endmodule
`default_nettype wire
