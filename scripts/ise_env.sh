# Source this file to put Xilinx ISE 14.7 (Linux) on PATH. Override the install with ISE_DS=/path.
ISE_DS=${ISE_DS:-/opt/Xilinx/14.7/ISE_DS}
[[ -f $ISE_DS/settings64.sh ]] || { echo "ISE not found at $ISE_DS (set ISE_DS)" >&2; return 1; }
_nounset=$(set +o | grep nounset); set +u
# explicit location argument: settings64.sh otherwise guesses it from the caller's $@
source "$ISE_DS/settings64.sh" "$ISE_DS" >/dev/null
eval "$_nounset"; unset _nounset
