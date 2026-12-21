#!/usr/bin/env bash
# sim/run_random.sh [N=300] [first_seed=1]: differential test, RTL (ISim) vs C model, 2000 cycles each.
# A failing seed is saved under sim/regress/seed_<S>/ (prog.hex, dmem.hex) and replayed by run_all.sh.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=/dev/null
source "$root/scripts/ise_env.sh"
n=${1:-300}
first=${2:-1}
cycles=2000
bin=$root/tools/bin
"$root/sim/run_sim.sh" tb_cpu >/dev/null           # build tools + simulation executable
work=$root/sim/work/tb_cpu
mkdir -p "$root/sim/regress"
cd "$work"
fails=0
for ((s = first; s < first + n; s++)); do
    "$bin/randprog" --seed "$s" --out prog.hex
    mv prog.dmem.hex dmem.hex
    rm -f state.txt
    timeout 120 ./tb_cpu.exe -tclbatch run.cmd -testplusarg "CYCLES=$cycles" >sim.log 2>&1 || true
    "$bin/metafas16_model" prog.hex --dmem dmem.hex --steps "$cycles" >model.txt
    if grep -q '^RESULT: PASS' sim.log && "$bin/statecmp" state.txt model.txt >diff.txt; then
        :
    else
        fails=$((fails + 1))
        echo "seed $s FAILED: $(head -1 diff.txt 2>/dev/null || grep '^RESULT' sim.log)"
        mkdir -p "$root/sim/regress/seed_$s"
        cp prog.hex dmem.hex "$root/sim/regress/seed_$s/"
    fi
done
echo "random differential: $n seeds ($first..$((first + n - 1))), $fails mismatches"
[[ $fails -eq 0 ]]
