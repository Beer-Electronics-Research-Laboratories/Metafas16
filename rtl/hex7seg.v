`default_nettype none
// Hex digit -> 7-segment code, common cathode: bit 7..0 = DP g f e d c b a, 1 = lit.
// Same table as the hex_to_7seg.vhd entity, written in Verilog so the project stays one language.
module hex7seg (
    input  wire [3:0] hex_in,
    output reg  [7:0] seven_seg
);
    always @* begin
        case (hex_in)
            4'b0000: seven_seg = 8'b00111111;   // 0
            4'b0001: seven_seg = 8'b00000110;   // 1
            4'b0010: seven_seg = 8'b01011011;   // 2
            4'b0011: seven_seg = 8'b01001111;   // 3
            4'b0100: seven_seg = 8'b01100110;   // 4
            4'b0101: seven_seg = 8'b01101101;   // 5
            4'b0110: seven_seg = 8'b01111101;   // 6
            4'b0111: seven_seg = 8'b00000111;   // 7
            4'b1000: seven_seg = 8'b01111111;   // 8
            4'b1001: seven_seg = 8'b01101111;   // 9
            4'b1010: seven_seg = 8'b01110111;   // A
            4'b1011: seven_seg = 8'b01111100;   // b
            4'b1100: seven_seg = 8'b00111001;   // C
            4'b1101: seven_seg = 8'b01011110;   // d
            4'b1110: seven_seg = 8'b01111001;   // E
            4'b1111: seven_seg = 8'b01110001;   // F
            default: seven_seg = 8'b00000000;
        endcase
    end
endmodule
`default_nettype wire
