`timescale 1ns / 1ps
// ALU: every funct x corner values + random pairs, against independent expressions.
module tb_alu;
    reg  [15:0] a, b;
    reg  [2:0]  f;
    wire [15:0] y;
    wire        zero;
    alu dut (.A(a), .B(b), .alu_f(f), .alu_y(y), .zero(zero));

    integer errors, checks, i, j, k, r;
    reg [15:0] corner [0:4];

    // reference: SLT uses explicit sign logic (not $signed, not bit 15 of A-B)
    function [15:0] ref;
        input [2:0]  fn;
        input [15:0] x, z;
        begin
            case (fn)
                3'd0: ref = x + z;
                3'd1: ref = x - z;
                3'd2: ref = x & z;
                3'd3: ref = x | z;
                3'd4: ref = x ^ z;
                3'd5: ref = (x[15] != z[15]) ? {15'd0, x[15]} : {15'd0, (x[14:0] < z[14:0])};
                3'd6: ref = x << z[3:0];
                default: ref = x >> z[3:0];
            endcase
        end
    endfunction

    task check;
        input [2:0]  fn;
        input [15:0] x, z;
        reg [15:0] e;
        begin
            f = fn; a = x; b = z; #1;
            e = ref(fn, x, z);
            checks = checks + 1;
            if (y !== e || zero !== (e == 16'd0)) begin
                errors = errors + 1;
                if (errors < 10)
                    $display("ALU mismatch f=%0d a=%h b=%h: y=%h zero=%b, expected %h", fn, x, z, y, zero, e);
            end
        end
    endtask

    initial begin
        errors = 0; checks = 0;
        corner[0] = 16'h0000; corner[1] = 16'h0001; corner[2] = 16'h7FFF;
        corner[3] = 16'h8000; corner[4] = 16'hFFFF;
        for (k = 0; k < 8; k = k + 1) begin
            for (i = 0; i < 5; i = i + 1)
                for (j = 0; j < 5; j = j + 1)
                    check(k[2:0], corner[i], corner[j]);
            for (r = 0; r < 300; r = r + 1)
                check(k[2:0], $random, $random);
        end
        // signed-compare traps: subtraction overflows
        check(3'd5, 16'h8000, 16'h0001);   // -32768 < 1  -> 1
        check(3'd5, 16'h7FFF, 16'hFFFF);   // 32767 < -1  -> 0
        $display("tb_alu: %0d checks, %0d errors", checks, errors);
        if (errors == 0) $display("RESULT: PASS");
        else             $display("RESULT: FAIL %0d ALU mismatches", errors);
        $finish;
    end
endmodule
