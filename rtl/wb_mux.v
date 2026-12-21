`default_nettype none
module wb_mux (
    input  wire [15:0] alu_y,
    input  wire [15:0] rdata,
    input  wire [15:0] pc_link,
    input  wire [15:0] imm_merge,
    input  wire [1:0]  WBSel,
    output reg  [15:0] wb_data
);
    always @* begin
        case (WBSel)
            2'd0:    wb_data = alu_y;
            2'd1:    wb_data = rdata;
            2'd2:    wb_data = pc_link;
            default: wb_data = imm_merge;
        endcase
    end
endmodule
`default_nettype wire
