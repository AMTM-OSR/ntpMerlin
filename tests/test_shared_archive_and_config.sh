#!/bin/sh
# The shared archive is installed only when it matches its MD5, and a clean config isn't rewritten.
# Usage: tests/test_shared_archive_and_config.sh [path/to/ntpmerlin.sh]
S="$(cd "$(dirname "${1:-ntpmerlin.sh}")" && pwd)/$(basename "${1:-ntpmerlin.sh}")"
T="${TMPDIR:-/tmp}/pr-test.$$"; mkdir -p "$T" || exit 1; trap 'rm -rf "$T"' EXIT; rc=0; cd "$T" || exit 1
ok() { echo "PASS $1"; }; no() { echo "FAIL $1"; rc=1; }
check() { if eval "$2"; then ok "$1"; else no "$1"; fi; }
fn() { awk -v n="$1()" '$0==n{f=1} f{print} f&&/^}/{exit}' "$S"; }
ino() { ls -i "$1" | awk '{print $1}'; }

# A config with nothing to clean isn't rewritten; one with quotes or CRLF still is.
eval "$(fn Conf_Exists)"; eval "$(fn _DOStoUNIX_)"; SCRIPT_CONF=conf
dos2unix() { tr -d '\r' < "$1" > "$1.u" && mv -f "$1.u" "$1"; }
printf 'OUTPUTTIMEMODE=unix\nDAYSTOKEEP=30\nLASTXRESULTS=10\nSTORAGELOCATION=jffs\nJFFS_MSGLOGTIME=0\nTIMESERVER=ntpd\n' > conf
before=$(ino conf); Conf_Exists
check "clean config isn't rewritten" "[ \"\$(ino conf)\" = '$before' ]"
printf 'OUTPUTTIMEMODE="unix"\r\nDAYSTOKEEP=30\r\nLASTXRESULTS=10\r\nSTORAGELOCATION=jffs\r\nJFFS_MSGLOGTIME=0\r\nTIMESERVER=ntpd\r\n' > conf
Conf_Exists
check "line endings are still fixed" "! grep -q \"\$(printf '\\r')\" conf"
check "quotes are still removed" "grep -qx 'OUTPUTTIMEMODE=unix' conf"

# The archive and its hash, as published.
eval "$(fn Update_File)"
SHARED_DIR=$T/shared; SHARED_REPO=repo; TEMP_DIR=$T/tmp; PASS=; ERR=; mkdir -p "$SHARED_DIR" "$TEMP_DIR"
Print_Output() { :; }; _MoveToSharedLibsDir_() { :; }; _CheckStuckCmdsConfig_() { :; }
tgz=shared-jy.tar.gz; mkdir src; echo chart > src/chart.js; ( cd src && tar -czf "../$tgz" chart.js )
md5sum "$tgz" | awk '{print $1}' > "$tgz.md5"
echo old > "$SHARED_DIR/$tgz.md5"

# A valid tarball that isn't the published one (a stale CDN copy, a proxy) is refused.
mkdir other; echo stale > other/chart.js; ( cd other && tar -czf "../stale.tgz" chart.js )
Download_File() { case "$2" in *.md5) cp "$T/$tgz.md5" "$3" ;; *) cp "$T/stale.tgz" "$3" ;; esac; }
Update_File "$tgz" > /dev/null 2>&1; r=$?
check "archive not matching its MD5 isn't extracted" "[ $r != 0 ] && [ ! -e '$SHARED_DIR/chart.js' ]"
check "archive not matching its MD5 is retried later" "grep -qx old '$SHARED_DIR/$tgz.md5' && [ ! -e '$SHARED_DIR/$tgz' ]"

Download_File() { case "$2" in *.md5) cp "$T/$tgz.md5" "$3" ;; *) cp "$T/$tgz" "$3" ;; esac; }
Update_File "$tgz" > /dev/null 2>&1; r=$?
check "matching archive is installed" "[ $r = 0 ] && grep -qx chart '$SHARED_DIR/chart.js' && cmp -s '$SHARED_DIR/$tgz.md5' '$T/$tgz.md5'"

sh -n "$S" && ok syntax || no syntax
exit $rc
