#!/usr/bin/env bash
# build/program.sh [bitfile]: download the bitstream to the FPGA over the on-board USB JTAG with iMPACT.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=/dev/null
source "$root/scripts/ise_env.sh"
# no windrvr6 kernel module on modern Linux: Xilinx's libusb shim lets iMPACT reach the USB cable
[[ -f /opt/Xilinx/usb-driver/libusb-driver.so ]] && export LD_PRELOAD=/opt/Xilinx/usb-driver/libusb-driver.so
bit=$(readlink -f "${1:-$root/build/out/top_s3e1600.bit}")
[[ -f $bit ]] || { echo "program.sh: $bit not found (run build/build.sh first)" >&2; exit 1; }
cd "$(mktemp -d)"

# 1) identify the JTAG chain and find the XC3S1600E position (the board's chain also holds a PROM/CPLD)
printf 'setMode -bs\nsetCable -port auto\nIdentify -inferir\nquit\n' >identify.cmd
impact -batch identify.cmd >identify.log 2>&1 || true
pos=
while IFS= read -r line; do
    [[ $line =~ ^\'([0-9]+)\'.*[Xx][Cc]3[Ss]1600[Ee] ]] && pos=${BASH_REMATCH[1]}
done <identify.log
if [[ -z $pos ]]; then
    echo "program.sh: no XC3S1600E found on the JTAG chain. iMPACT said:" >&2
    grep -iE 'ERROR|WARNING|cable|ID =' identify.log >&2 || tail -20 identify.log >&2
    exit 1
fi

# 2) program that device
printf 'setMode -bs\nsetCable -port auto\nIdentify -inferir\nassignFile -p %s -file "%s"\nprogram -p %s\nquit\n' "$pos" "$bit" "$pos" >program.cmd
impact -batch program.cmd | tee program.log
grep -q 'Programmed successfully' program.log || { echo "program.sh: programming did not report success" >&2; exit 1; }
