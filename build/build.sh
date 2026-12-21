#!/usr/bin/env bash
# build/build.sh [--prog programs/foo.asm]: xst -> ngdbuild -> map -> par -> trce -> bitgen for the board.
# Default program: programs/demo_counter.asm. Outputs (bit file, reports) are copied to build/out/.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=/dev/null
source "$root/scripts/ise_env.sh"
prog=$root/programs/demo_counter.asm
if [[ ${1:-} == --prog ]]; then prog=$(readlink -f "${2:?--prog needs a .asm file}"); fi
[[ -f $prog ]] || { echo "build.sh: no such program $prog" >&2; exit 1; }

top=top_s3e1600
part=xc3s1600e-4-fg320
work=$root/build/work
out=$root/build/out
rm -rf "$work"; mkdir -p "$work" "$out"

"$root/tools/build_tools.sh" >/dev/null
"$root/tools/bin/asm" "$prog" "$work/imem.hex"      # XST reads imem.hex from its run directory
cd "$work"

step() { echo "==== $1"; shift; "$@" >"$LOGNAME.log" 2>&1 || { tail -30 "$LOGNAME.log"; echo "build.sh: FAILED at $LOGNAME" >&2; exit 1; }; }

for f in "$root"/rtl/*.v; do echo "verilog work \"$f\""; done >"$top.prj"
cat >"$top.xst" <<XST
run
-ifn $top.prj
-ifmt mixed
-top $top
-p $part
-ofn $top
-ofmt NGC
-opt_mode Speed
-opt_level 1
XST

LOGNAME=xst;      step "xst"      xst -ifn "$top.xst" -ofn "$top.syr"
grep -q '^ERROR:' "$top.syr" && { grep '^ERROR:' "$top.syr"; exit 1; }
LOGNAME=ngdbuild; step "ngdbuild" ngdbuild -intstyle silent -quiet -uc "$root/build/$top.ucf" -p "$part" "$top.ngc" "$top.ngd"
LOGNAME=map;      step "map"      map -intstyle silent -p "$part" -w -o "${top}_map.ncd" "$top.ngd" "$top.pcf"
LOGNAME=par;      step "par"      par -intstyle silent -w "${top}_map.ncd" "$top.ncd" "$top.pcf"
LOGNAME=trce;     step "trce"     trce -intstyle silent -v 10 -o "$top.twr" "$top.ncd" "$top.pcf"
LOGNAME=bitgen;   step "bitgen"   bitgen -intstyle silent -w -g StartupClk:JtagClk -g UnusedPin:PullNone "$top.ncd" "$top.bit" "$top.pcf"

cp "$top.bit" "$top.syr" "${top}_map.mrp" "$top.par" "$top.twr" "$top.pad" "$work/imem.hex" "$out/" 2>/dev/null || true
cp "$work"/*.par "$work"/*.twr "$out/" 2>/dev/null || true

echo; echo "==================== build summary ($(basename "$prog")) ===================="
echo "latches inferred : $(grep -ci 'inferred.*latch' "$top.syr" || true)"
grep -E 'Found 256x16-bit (ROM|single-port RAM)|256x16-bit .*(ROM|RAM)  +: ' "$top.syr" | sort -u | sed 's/^ */  /' || true
grep -E 'Number of Slices:|Number of Slice Flip Flops:|Number of 4 input LUTs:' "$top.syr" | sed 's/^ */  /' || true
grep -E 'Number of (occupied )?Slices:|Total Number of 4 input LUTs|Number of Slice Flip Flops|Number of BUFGMUXs|Number of DCMs' "${top}_map.mrp" | sed 's/^ */  /' || true
echo "CPU clock constraint (derived 40 ns):"
sed -n '/PERIOD analysis for net "clkdv"/,/Clock Uncertainty/p' "$top.twr" \
    | grep -E 'timing errors|Minimum period|Slack:|Source:|Destination:|Data Path Delay' | head -6 | sed 's/^ */  /' || true
grep -E 'Maximum frequency' "$top.twr" | sed 's/^ */  /' || true
grep -E 'All constraints were met|constraint.*not met' "$top.twr" | head -2 | sed 's/^ */  /' || true
echo "bitstream        : $out/$top.bit"
