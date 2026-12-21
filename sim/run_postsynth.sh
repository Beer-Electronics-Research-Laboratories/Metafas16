#!/usr/bin/env bash
# sim/run_postsynth.sh: XST (short debounce/slow-clock generics) -> netgen -> ISim of top_s3e1600 on demo_counter.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=/dev/null
source "$root/scripts/ise_env.sh"
work=$root/sim/work/postsynth
rm -rf "$work"; mkdir -p "$work"
"$root/tools/build_tools.sh" >/dev/null
"$root/tools/bin/asm" "$root/programs/demo_counter.asm" "$work/imem.hex"
cd "$work"

for f in "$root"/rtl/*.v; do echo "verilog work \"$f\""; done >top.prj
cat >top.xst <<XST
run
-ifn top.prj
-ifmt mixed
-top top_s3e1600
-p xc3s1600e-4-fg320
-ofn top_s3e1600
-ofmt NGC
-opt_mode Speed
-generics { DEBOUNCE_BITS=4 SLOW_TICKS=6 }
XST
xst -ifn top.xst -ofn top.syr >xst.log 2>&1 || { tail -20 xst.log; echo "RESULT: FAIL xst"; exit 1; }
netgen -intstyle silent -ofmt verilog -sim -w top_s3e1600.ngc top_s3e1600_synthesis.v >netgen.log 2>&1 \
    || { tail -20 netgen.log; echo "RESULT: FAIL netgen"; exit 1; }
{
    echo "verilog work \"$work/top_s3e1600_synthesis.v\""
    echo "verilog work \"$root/sim/tb_top_s3e1600.v\""
    echo "verilog work \"$XILINX/verilog/src/glbl.v\""
} >sim.prj
fuse -intstyle ise -incremental -L unisims_ver -prj sim.prj -o tb.exe work.tb_top_s3e1600 work.glbl >fuse.log 2>&1 \
    || { grep -E '^(ERROR|WARNING):HDLCompilers?' fuse.log || tail -20 fuse.log; echo "RESULT: FAIL fuse"; exit 1; }
printf 'run all\nquit\n' >run.cmd
timeout "${ISIM_TIMEOUT:-900}" ./tb.exe -tclbatch run.cmd >sim.log 2>&1 || true
grep -E '^(FAIL|RESULT)' sim.log || tail -10 sim.log
grep -q '^RESULT: PASS' sim.log
