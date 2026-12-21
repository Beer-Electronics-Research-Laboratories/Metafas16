#!/usr/bin/env bash
# sim/run_sim.sh <tb_name> [prog.asm|prog.hex]
# Builds the host tools, assembles the program, compiles with fuse, runs ISim, greps RESULT.
# tb_cpu is additionally compared against the C model (statecmp). Exit code != 0 on any failure.
# Environment: CYCLES (tb_cpu instruction limit, default 100000), DMEM (dmem hex for tb_cpu),
#              SIM_NOBUILD=1 (reuse an existing simulation executable).
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=/dev/null
source "$root/scripts/ise_env.sh"
tb=${1:?usage: run_sim.sh <tb_name> [prog.asm|prog.hex]}
prog=${2:+$(readlink -f "$2")}
dmem=${DMEM:+$(readlink -f "$DMEM")}
CYCLES=${CYCLES:-100000}
"$root/tools/build_tools.sh" >/dev/null

work=$root/sim/work/$tb
mkdir -p "$work"
cd "$work"
rm -f state.txt dmem.hex

if [[ -z $prog ]]; then
    for ((i = 0; i < 256; i++)); do echo 0000; done >prog.hex
elif [[ $prog == *.asm ]]; then
    "$root/tools/bin/asm" "$prog" prog.hex
else
    cp "$prog" prog.hex
fi
[[ -n $dmem ]] && cp "$dmem" dmem.hex

if [[ -z ${SIM_NOBUILD:-} || ! -x $tb.exe ]]; then
    {
        for f in "$root"/rtl/*.v "$root/sim/$tb.v" "$XILINX/verilog/src/glbl.v"; do echo "verilog work \"$f\""; done
    } >"$tb.prj"
    fuse -intstyle ise -incremental -L unisims_ver -prj "$tb.prj" -o "$tb.exe" "work.$tb" work.glbl >fuse.log 2>&1 \
        || { grep -E '^(ERROR|WARNING):HDLCompilers?' fuse.log || tail -20 fuse.log; echo "RESULT: FAIL fuse"; exit 1; }
fi

printf 'run all\nquit\n' >run.cmd
timeout "${ISIM_TIMEOUT:-600}" "./$tb.exe" -tclbatch run.cmd -testplusarg "CYCLES=$CYCLES" >sim.log 2>&1 || true
grep -vE '^(WARNING: (Please|ISim will)|This is a Lite|Time resolution|Simulator is doing|Finished circuit|Stopped at|ISim )' sim.log || true

[[ $(grep -c '^RESULT:' sim.log) -eq 1 ]] || { echo "RESULT: FAIL no single RESULT line"; exit 1; }
grep -q '^RESULT: PASS' sim.log || exit 1

if [[ $tb == tb_cpu ]]; then
    margs=(); [[ -f dmem.hex ]] && margs=(--dmem dmem.hex)
    "$root/tools/bin/metafas16_model" prog.hex "${margs[@]}" --steps "$CYCLES" >model.txt
    "$root/tools/bin/statecmp" state.txt model.txt || { echo "RESULT: FAIL RTL differs from model"; exit 1; }
    echo "model comparison: identical"
fi
