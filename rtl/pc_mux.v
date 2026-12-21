`default_nettype none
module pc_mux (
    input  wire [11:0] pc_plus1,
    input  wire [11:0] br_tgt,
    input  wire [11:0] imm12,
    input  wire [11:0] rd1,
    input  wire [1:0]  PCSrc,
    output reg  [11:0] pc_next
);
    always @* begin
        case (PCSrc)
            2'd0:    pc_next = pc_plus1;
            2'd1:    pc_next = br_tgt;
            2'd2:    pc_next = imm12;
            default: pc_next = rd1;
        endcase
    end
endmodule
`default_nettype wire
