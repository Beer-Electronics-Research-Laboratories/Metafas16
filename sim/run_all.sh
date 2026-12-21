#!/usr/bin/env bash
# sim/run_all.sh: every test of spec section 6, then a pass/fail table. RANDOM_N (default 300) sets the seeds.
set -uo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
log=$(mktemp)
trap 'rm -f "$log"' EXIT
names=(); results=()

record() { names+=("$1"); results+=("$2"); printf '%-6s %s\n' "$2" "$1"; }
run() {                                  # run <name> <cmd...>
    local name=$1; shift
    if "$@" >"$log" 2>&1; then record "$name" PASS
    else record "$name" FAIL; tail -15 "$log" | sed 's/^/        /'; fi
}
# prog_check <name> <program.asm> <state line>...: run tb_cpu (incl. model compare), then check spec values
prog_check() {
    local name=$1 asm=$2 l; shift 2
    if ! "$root/sim/run_sim.sh" tb_cpu "$root/programs/$asm" >"$log" 2>&1; then
        record "$name" FAIL; tail -10 "$log" | sed 's/^/        /'; return
    fi
    for l in "$@"; do
        grep -qxF -- "$l" "$root/sim/work/tb_cpu/state.txt" || { record "$name" FAIL; echo "        missing $l"; return; }
    done
    record "$name" PASS
}

run "host tools (66 checks)"            "$root/tools/test_tools.sh"
run "tb_alu"                            "$root/sim/run_sim.sh" tb_alu
run "tb_regfile"                        "$root/sim/run_sim.sh" tb_regfile
run "tb_vectors (21 vectors)"           "$root/sim/run_sim.sh" tb_vectors
prog_check "program: sum 1..10"         sum.asm         "M[00]=0037" PC=006
prog_check "program: nested call"       nested_call.asm "M[00]=0003" SP=0000 PC=002
prog_check "program: protection"        protect.asm     PC=00c SP=fffe R1=fffc R2=0000 R3=0000 R4=0000 R5=0000 R7=0001 "M[00]=0009"
prog_check "program: all instructions"  all_instr.asm   "M[00]=c22e" SP=0000 PC=059
for d in "$root"/sim/regress/seed_*/; do
    [[ -d $d ]] || continue
    run "regress $(basename "$d")" env DMEM="$d/dmem.hex" CYCLES=2000 "$root/sim/run_sim.sh" tb_cpu "$d/prog.hex"
done
run "random differential (${RANDOM_N:-300} seeds)" "$root/sim/run_random.sh" "${RANDOM_N:-300}"

echo; echo "================ summary ================"
fails=0
for i in "${!names[@]}"; do printf '%-6s %s\n' "${results[$i]}" "${names[$i]}"; [[ ${results[$i]} == PASS ]] || fails=$((fails + 1)); done
echo "$((${#names[@]} - fails)) passed, $fails failed"
[[ $fails -eq 0 ]]
