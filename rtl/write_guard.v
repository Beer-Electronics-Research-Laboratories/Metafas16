`default_nettype none
// R0 and R6 are never written; R7 only by JAL or POP
module write_guard (
    input  wire       RegWrite,
    input  wire [2:0] WA,
    input  wire       JAL,
    input  wire       IsPOP,
    output wire       rf_we
);
    assign rf_we = RegWrite & (((WA >= 3'd1) && (WA <= 3'd5)) || ((WA == 3'd7) && (JAL || IsPOP)));
endmodule
`default_nettype wire
