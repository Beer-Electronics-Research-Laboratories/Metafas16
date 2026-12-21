`default_nettype none
module alu (
    input  wire [15:0] A,
    input  wire [15:0] B,
    input  wire [2:0]  alu_f,
    output reg  [15:0] alu_y,
    output wire        zero
);
    always @* begin
        case (alu_f)
            3'd0:    alu_y = A + B;
            3'd1:    alu_y = A - B;
            3'd2:    alu_y = A & B;
            3'd3:    alu_y = A | B;
            3'd4:    alu_y = A ^ B;
            3'd5:    alu_y = ($signed(A) < $signed(B)) ? 16'd1 : 16'd0;  // true signed compare
            3'd6:    alu_y = A << B[3:0];
            default: alu_y = A >> B[3:0];
        endcase
    end
    assign zero = (alu_y == 16'd0);
endmodule
`default_nettype wire
