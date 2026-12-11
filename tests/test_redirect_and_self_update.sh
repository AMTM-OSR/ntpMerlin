#!/bin/sh
# NTP redirect rules don't pile up, and a self-update installs only a valid script.
# Usage: tests/test_redirect_and_self_update.sh [path/to/ntpmerlin.sh]
S="$(cd "$(dirname "${1:-ntpmerlin.sh}")" && pwd)/$(basename "${1:-ntpmerlin.sh}")"
T="${TMPDIR:-/tmp}/pr-test.$$"; mkdir -p "$T" || exit 1; trap 'rm -rf "$T"' EXIT; rc=0; cd "$T" || exit 1
ok() { echo "PASS $1"; }; no() { echo "FAIL $1"; rc=1; }
check() { if eval "$2"; then ok "$1"; else no "$1"; fi; }
fn() { awk -v n="$1()" '$0==n{f=1} f{print} f&&/^}/{exit}' "$S"; }

# Creating the redirect again deletes the REJECT rules before it inserts them.
eval "$(fn NTP_Redirect)"
iptables() {
	case "$*" in
		*-nvL*) echo '1 all state RELATED,ESTABLISHED' ;;
		*"FORWARD"*REJECT*) echo "$1" >> ipt ;;
	esac
}
ip6tables() { :; }; Auto_DNSMASQ() { :; }; LAN_IPaddr=192.0.2.1
NTP_Redirect create
check "REJECT rules deleted before they are inserted" "[ \"\$(tr '\n' ' ' < ipt)\" = '-D -D -I -I ' ]"

# A self-update installs the download only when it is a valid shell script.
eval "$(fn _DownloadScriptUpdate_)"
Print_Output() { :; }; TEMP_DIR=$T; SCRIPT_NAME=ntpMerlin; SCRIPT_NAME_LOWER=ntpmerlin; SCRIPT_REPO=repo
SCRIPT_FPATH=$T/installed.sh; echo 'echo installed' > "$SCRIPT_FPATH"
Download_File() { printf '<!DOCTYPE html>\n<html><body>Sign in to continue</body></html>\n' > "$3"; }
_DownloadScriptUpdate_; r=$?
check "a page served instead of the script fails the update" "[ $r != 0 ]"
check "a page served instead of the script keeps the installed script" "grep -qx 'echo installed' '$SCRIPT_FPATH'"
check "a page served instead of the script leaves no temp file" "[ -z \"\$(ls '$T' | grep TMP)\" ]"
Download_File() { return 22; }
_DownloadScriptUpdate_; r=$?
check "a failed download fails the update" "[ $r != 0 ] && grep -qx 'echo installed' '$SCRIPT_FPATH'"
Download_File() { echo 'echo updated' > "$3"; }
_DownloadScriptUpdate_; r=$?
check "a valid script is installed" "[ $r = 0 ] && grep -qx 'echo updated' '$SCRIPT_FPATH'"

sh -n "$S" && ok syntax || no syntax
exit $rc
