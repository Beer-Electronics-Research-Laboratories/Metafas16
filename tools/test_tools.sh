#!/usr/bin/env bash
# Phase 1 self-test: spec vectors (6.3), program tests (6.4 items 1-4), assembler errors, helper tools.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
bin=$here/bin
"$here/build_tools.sh" >/dev/null
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pass=0 fail=0
ok()  { pass=$((pass + 1)); printf 'PASS  %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf 'FAIL  %s: %s\n' "$1" "$2"; }

# hexfile <file> <idx:hexword> ... : 256 words, zero except the listed ones
hexfile() {
    local f=$1 i; shift
    declare -A w=()
    for e in "$@"; do w[$((16#${e%%:*}))]=${e#*:}; done
    for ((i = 0; i < 256; i++)); do printf '%04x\n' "$((16#${w[$i]:-0}))"; done >"$f"
}

# check_words <name> <hexfile> <addr:word>... : listed words match, all others are 0000
check_words() {
    local name=$1 f=$2 i; shift 2
    declare -A w=()
    for e in "$@"; do w[$((16#${e%%:*}))]=${e#*:}; done
    mapfile -t got <"$f"
    [[ ${#got[@]} -eq 256 ]] || { bad "$name" "hex has ${#got[@]} lines, want 256"; return; }
    for ((i = 0; i < 256; i++)); do
        local want; want=$(printf '%04x' "$((16#${w[$i]:-0}))")
        [[ ${got[$i]} == "$want" ]] || { bad "$name" "word $i is ${got[$i]}, want $want"; return; }
    done
    ok "$name"
}

# expect <name> <dumpfile> <line>... : each line present verbatim in the state dump
expect() {
    local name=$1 f=$2 l; shift 2
    for l in "$@"; do
        grep -qxF -- "$l" "$f" || { bad "$name" "missing '$l' in dump"; return; }
    done
    ok "$name"
}

echo "== 6.3 single-instruction vectors (model + assembler encoding) =="
# vec <n> <asm text> <hex> <pc hex> "<sets>" <dmem idx:word|-> <expected dump lines...>
vec() {
    local n=$1 text=$2 hex=$3 pc=$4 sets=$5 dm=$6; shift 6
    local idx=$(( pc & 255 )) args=() out
    hexfile "$tmp/p.hex" "$(printf '%x' "$idx"):${hex#0x}"
    if [[ $dm != - ]]; then hexfile "$tmp/d.hex" "$dm"; args=(--dmem "$tmp/d.hex"); fi
    printf '%s\n' "$text" >"$tmp/v.asm"
    if "$bin/asm" "$tmp/v.asm" "$tmp/v.hex" 2>"$tmp/v.err" \
        && [[ $(head -1 "$tmp/v.hex") == "$(printf '%04x' "$((hex))")" ]]; then
        ok "vec$n asm  '$text' = $hex"
    else bad "vec$n asm" "'$text' did not assemble to $hex: $(head -1 "$tmp/v.hex" 2>/dev/null) $(cat "$tmp/v.err")"; fi
    # shellcheck disable=SC2086
    "$bin/metafas16_model" "$tmp/p.hex" "${args[@]}" --steps 1 --set PC=$pc $sets >"$tmp/out"
    expect "vec$n model '$text'" "$tmp/out" "$@"
}
vec 1  "ADD R3, R1, R2"   0x0650 0 "R1=0x0005 R2=0x0007" - R3=000c
vec 2  "SUB R3, R1, R2"   0x0651 0 "R1=0x0005 R2=0x0007" - R3=fffe
vec 3  "AND R4, R1, R2"   0x0852 0 "R1=0x00F0 R2=0x0F30" - R4=0030
vec 4  "OR R4, R1, R2"    0x0853 0 "R1=0x00F0 R2=0x0F00" - R4=0ff0
vec 5  "XOR R4, R1, R2"   0x0854 0 "R1=0xFF00 R2=0x0FF0" - R4=f0f0
vec 6  "SLT R5, R1, R2"   0x0A55 0 "R1=0xFFFF R2=0x0001" - R5=0001
vec 7  "SLL R2, R1, R3"   0x045E 0 "R1=0x0001 R3=0x0004" - R2=0010
vec 8  "SRL R2, R1, R3"   0x045F 0 "R1=0x8000 R3=0x000F" - R2=0001
vec 9  "ADDI R2, R2, -1"  0x14BF 0 "R2=0x000A" - R2=0009
vec 10 "LW R1, 3(R2)"     0x2283 0 "R2=0x0010" 13:beef R1=beef
vec 11 "SW R1, 0(R0)"     0x3200 0 "R1=0x0037" - "M[00]=0037"
vec 12 "BEQ R1, R0, 2"    0x4202 0x010 "R1=0x0000" - PC=013
vec 13 "BNE R2, R0, -3"   0x543D 4 "R2=0x0009" - PC=002
vec 14 "LUI R1, 0x12"     0x6212 0 "R1=0x0034" - R1=1234
vec 15 "LLI R1, 0x34"     0x7234 0 "R1=0xAB00" - R1=ab34
vec 16 "J 0x020"          0x8020 6 "" - PC=020
vec 17 "JAL 0x040"        0x9040 5 "" - R7=0006 PC=040
vec 18 "JR R7"            0xA1C0 0 "R7=0x0006" - PC=006
vec 19 "PUSH R7"          0xBE00 0 "R7=0x0006" - SP=ffff "M[ff]=0006"
vec 20 "POP R7"           0xCE00 0 "SP=0xFFFF" ff:0006 R7=0006 SP=0000
vec 21 "ADDSP -4"         0xD03C 0 "" - SP=fffc

echo "== 6.4 programs =="
prog() { "$bin/asm" "$root/programs/$1.asm" "$tmp/$1.hex"; }
prog sum && check_words "sum.asm = spec hex" "$tmp/sum.hex" 0:1200 1:140A 2:0250 3:14BF 4:543D 5:3200 6:8006
"$bin/metafas16_model" "$tmp/sum.hex" >"$tmp/sum.out"
expect "sum: M[0]=0x37, halts at 006" "$tmp/sum.out" "M[00]=0037" PC=006

prog nested_call && check_words "nested_call.asm = spec hex" "$tmp/nested_call.hex" \
    0:9004 1:3200 2:8002 4:BE00 5:1241 6:900A 7:CE00 8:A1C0 A:1242 B:A1C0
"$bin/metafas16_model" "$tmp/nested_call.hex" >"$tmp/nested.out"
expect "nested_call: M[0]=3 SP=0 halts at 002" "$tmp/nested.out" "M[00]=0003" SP=0000 PC=002

prog protect && check_words "protect.asm words" "$tmp/protect.hex" \
    0:9001 1:1209 2:3200 3:1E05 4:1C05 5:2E00 6:D03C 7:1380 8:CC00 9:C000 A:E000 B:F123 C:800C
"$bin/metafas16_model" "$tmp/protect.hex" >"$tmp/protect.out"
expect "protect: guard + reserved opcodes" "$tmp/protect.out" PC=00c SP=fffe R1=fffc R2=0000 R3=0000 R4=0000 R5=0000 R7=0001 "M[00]=0009"

prog all_instr && "$bin/metafas16_model" "$tmp/all_instr.hex" >"$tmp/all.out"
expect "all_instr: checksum c22e (derived independently in shell arithmetic), SP=0, halts at 059" "$tmp/all.out" "M[00]=c22e" SP=0000 PC=059

echo "== assembler error checks =="
# asmerr <name> <line number> <message fragment> <source...>
asmerr() {
    local name=$1 line=$2 frag=$3; shift 3
    printf '%s\n' "$@" >"$tmp/e.asm"
    if "$bin/asm" "$tmp/e.asm" "$tmp/e.hex" 2>"$tmp/e.err"; then bad "$name" "assembled without error"
    elif grep -q "e.asm:$line: error: .*$frag" "$tmp/e.err"; then ok "$name"
    else bad "$name" "wrong message: $(cat "$tmp/e.err")"; fi
}
asmerr "R0 as destination"   2 "destination" "NOP" "ADD R0, R1, R2"
asmerr "R6 as destination"   1 "destination" "ADDI SP, R1, 1"
asmerr "R7 as destination"   1 "destination" "LW R7, 0(R1)"
asmerr "POP R6"              1 "POP destination" "POP R6"
asmerr "POP R0"              1 "POP destination" "POP R0"
asmerr "imm6 out of range"   1 "out of range" "ADDI R1, R1, 32"
asmerr "unknown mnemonic"    1 "unknown mnemonic" "FOO R1"
asmerr "branch out of range" 3 "branch offset" "far:" "NOP" "BEQ R1, R2, near" ".org 100" "near: NOP"
asmerr "BLT without t="      1 "t=Rn" "BLT R1, R2, 0"
asmerr "undefined label"     1 "undefined" "J nowhere"
printf 'POP R7\nPOP R5\n' >"$tmp/e.asm"
"$bin/asm" "$tmp/e.asm" "$tmp/e.hex" && check_words "POP R7 / POP R5 accepted" "$tmp/e.hex" 0:CE00 1:CA00

echo "== helper tools =="
"$bin/randprog" --seed 7 --out "$tmp/r1.hex"
"$bin/randprog" --seed 7 --out "$tmp/r2.hex"
"$bin/randprog" --seed 8 --out "$tmp/r3.hex"
[[ $(wc -l <"$tmp/r1.hex") -eq 256 && $(wc -l <"$tmp/r1.dmem.hex") -eq 256 ]] && ok "randprog writes 256+256 words" || bad randprog "bad line count"
cmp -s "$tmp/r1.hex" "$tmp/r2.hex" && ! cmp -s "$tmp/r1.hex" "$tmp/r3.hex" && ok "randprog reproducible per seed" || bad randprog "seed handling"
# opcode / funct coverage over 20 seeds
declare -A ops=() fns=()
for s in $(seq 1 20); do
    "$bin/randprog" --seed "$s" --out "$tmp/c.hex"
    while read -r w; do
        ops[${w:0:1}]=1
        [[ ${w:0:1} == 0 ]] && fns[$((16#${w:3:1} & 7))]=1
    done <"$tmp/c.hex"
done
[[ ${#ops[@]} -eq 16 && ${#fns[@]} -eq 8 ]] && ok "randprog covers 16 opcodes and 8 functs" || bad randprog "coverage ${#ops[@]} ops ${#fns[@]} functs"
"$bin/metafas16_model" "$tmp/r1.hex" --dmem "$tmp/r1.dmem.hex" --steps 2000 >"$tmp/m1.out"
"$bin/metafas16_model" "$tmp/r1.hex" --dmem "$tmp/r1.dmem.hex" --steps 2000 >"$tmp/m2.out"
"$bin/statecmp" "$tmp/m1.out" "$tmp/m2.out" >/dev/null && ok "statecmp: identical dumps exit 0" || bad statecmp "identical dumps differ"
{ echo "PC=zzz"; tail -n +2 "$tmp/m1.out"; } >"$tmp/m3.out"
if "$bin/statecmp" "$tmp/m1.out" "$tmp/m3.out" >"$tmp/cmp.txt"; then bad statecmp "different dumps reported equal"
else ok "statecmp: difference found ($(cut -c1-60 "$tmp/cmp.txt"))"; fi
"$bin/metafas16_model" "$tmp/sum.hex" --trace 2>"$tmp/trace.txt" >/dev/null
[[ $(wc -l <"$tmp/trace.txt") -gt 5 ]] && ok "model --trace prints one line per instruction" || bad trace "no trace"

echo "---- $pass passed, $fail failed ----"
[[ $fail -eq 0 ]]
