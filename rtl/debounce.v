`default_nettype none
// 2-FF synchroniser + debounce. q follows din only after it has been stable for 2^CNT_BITS clocks
// (19 bits = 21 ms at 25 MHz). rise is a one-clock pulse when q goes high.
// Power-up values are declaration initialisers: these flops have no reset (the reset button feeds them).
module debounce #(
    parameter CNT_BITS = 19
) (
    input  wire clk,
    input  wire din,
    output wire q,
    output wire rise
);
    reg s0 = 1'b0, s1 = 1'b0, q_r = 1'b0, rise_r = 1'b0;
    reg [CNT_BITS-1:0] cnt = {CNT_BITS{1'b0}};

    always @(posedge clk) begin
        s0 <= din;
        s1 <= s0;
        rise_r <= 1'b0;
        if (s1 == q_r)
            cnt <= {CNT_BITS{1'b0}};
        else begin
            cnt <= cnt + 1'b1;
            if (&cnt) begin
                q_r    <= s1;
                rise_r <= s1;
                cnt    <= {CNT_BITS{1'b0}};
            end
        end
    end

    assign q    = q_r;
    assign rise = rise_r;
endmodule
`default_nettype wire
