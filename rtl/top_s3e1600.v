`default_nettype none
// Board top level for the Spartan-3E 1600E MicroBlaze Dev Kit (XC3S1600E-4FG320).
//   50 MHz -> DCM_SP (CLKDV /2) -> 25 MHz CPU clock.
//   BTN_SOUTH reset | BTN_WEST run/halt | BTN_EAST single step | BTN_NORTH slow/fast
//   SW[2:0] pick PC (0), registers (1-5, 7) or SP (6); SW[3] picks the byte shown on LED[7:0].
module top_s3e1600 #(
    parameter IMEM_INIT      = "imem.hex",
    parameter DEBOUNCE_BITS  = 19,        // 21 ms at 25 MHz
    parameter SLOW_TICKS     = 12500000   // 2 Hz at 25 MHz
) (
    input  wire       CLK_50MHZ,
    input  wire       BTN_SOUTH,
    input  wire       BTN_WEST,
    input  wire       BTN_EAST,
    input  wire       BTN_NORTH,
    input  wire [3:0] SW,
    output wire [7:0] LED
);
    // ---- clocking ----
    wire clk_in, clk0, clk0_bufg, clkdv, clk, locked;
    IBUFG u_ibufg (.I(CLK_50MHZ), .O(clk_in));
    DCM_SP #(
        .CLKIN_PERIOD(20.0),
        .CLKDV_DIVIDE(2.0),
        .CLK_FEEDBACK("1X"),
        .CLKIN_DIVIDE_BY_2("FALSE"),
        .CLKOUT_PHASE_SHIFT("NONE"),
        .DESKEW_ADJUST("SYSTEM_SYNCHRONOUS"),
        .DFS_FREQUENCY_MODE("LOW"),
        .DLL_FREQUENCY_MODE("LOW"),
        .DUTY_CYCLE_CORRECTION("TRUE"),
        .PHASE_SHIFT(0),
        .STARTUP_WAIT("FALSE")
    ) u_dcm (
        .CLKIN(clk_in), .CLKFB(clk0_bufg), .RST(1'b0),
        .PSCLK(1'b0), .PSEN(1'b0), .PSINCDEC(1'b0),
        .CLK0(clk0), .CLKDV(clkdv), .LOCKED(locked)
    );
    BUFG u_fb  (.I(clk0),  .O(clk0_bufg));
    BUFG u_clk (.I(clkdv), .O(clk));

    // ---- synchronise DCM lock and switches ----
    reg lk0 = 1'b0, lk1 = 1'b0;
    reg [3:0] sw0 = 4'd0, sw1 = 4'd0;
    always @(posedge clk) begin
        lk0 <= locked; lk1 <= lk0;
        sw0 <= SW;     sw1 <= sw0;
    end

    // ---- buttons ----
    wire south, west_unused, east_unused, north_unused;
    wire west_rise, east_rise, north_rise, south_rise_unused;
    debounce #(.CNT_BITS(DEBOUNCE_BITS)) u_db_s (.clk(clk), .din(BTN_SOUTH), .q(south),       .rise(south_rise_unused));
    debounce #(.CNT_BITS(DEBOUNCE_BITS)) u_db_w (.clk(clk), .din(BTN_WEST),  .q(west_unused), .rise(west_rise));
    debounce #(.CNT_BITS(DEBOUNCE_BITS)) u_db_e (.clk(clk), .din(BTN_EAST),  .q(east_unused), .rise(east_rise));
    debounce #(.CNT_BITS(DEBOUNCE_BITS)) u_db_n (.clk(clk), .din(BTN_NORTH), .q(north_unused), .rise(north_rise));

    wire rst = ~lk1 | south;        // held while the DCM is unlocked or the reset button is down

    // ---- run / speed state and clock enable ----
    reg run  = 1'b0;                // starts halted
    reg fast = 1'b0;                // starts slow
    reg [24:0] pre = 25'd0;
    wire tick = (pre == SLOW_TICKS - 1);
    always @(posedge clk) begin
        pre <= (tick | rst) ? 25'd0 : pre + 25'd1;
        if (rst) begin
            run  <= 1'b0;
            fast <= 1'b0;
        end else begin
            if (west_rise)  run  <= ~run;
            if (north_rise) fast <= ~fast;
        end
    end
    wire ce = run ? (fast | tick) : east_rise;

    // ---- CPU and LED display ----
    wire [15:0] dbg_val;
    metafas16_cpu #(.IMEM_INIT(IMEM_INIT)) u_cpu (
        .clk(clk), .rst(rst), .ce(ce), .dbg_sel(sw1[2:0]),
        .dbg_val(dbg_val), .pc(), .instr()
    );
    assign LED = sw1[3] ? dbg_val[15:8] : dbg_val[7:0];
endmodule
`default_nettype wire
