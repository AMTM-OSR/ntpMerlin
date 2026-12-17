#!/bin/sh
set -eu

# Exercise just the cron entry point, without calling Entware or the router.
generate=$(sed -n '/^[[:space:]]*generate)$/,/^[[:space:]]*outputcsv)$/p' \
    "$(dirname "$0")/../ntpmerlin.sh" | sed '$d')
test -n "$generate"
tmp=$(mktemp -d)
trap 'rm -f "$tmp/config"; rmdir "$tmp"' EXIT
SCRIPT_CONF=$tmp/config
WARN=warning

NTP_Ready() { :; }
Entware_Ready() { SCRIPT_CONF=$tmp/before_mount; }
_SetParameters_() { SCRIPT_CONF=$tmp/config; }
Check_Lock() { echo lock; [ "${busy:-no}" = no ] || exit 1; }
Clear_Lock() { echo unlock; }
Print_Output() { [ "$3" = "$WARN" ] && echo warning; }
TimeServer_ServiceCheck() { echo "service $*"; }
Get_TimeServer_Stats() { echo stats; }

run_generate() (
    eval "case generate in $generate esac"
)

check_skip() {
    if result=$(run_generate); then
        echo "Unexpected success: $result" >&2
        exit 1
    fi
    test "$result" = 'lock
warning
unlock'
}

check_skip
for settings in '' 'DAYSTOKEEP=30' 'TIMESERVER=' 'TIMESERVER=other' \
    'TIMESERVER=chronyd
TIMESERVER=ntpd'; do
    printf '%s\n' "$settings" > "$SCRIPT_CONF"
    check_skip
done

for daemon in chronyd ntpd; do
    printf 'TIMESERVER=%s\n' "$daemon" > "$SCRIPT_CONF"
    result=$(run_generate)
    test "$result" = "lock
service false $daemon
stats
unlock"
done

busy=yes
if result=$(run_generate); then exit 1; fi
test "$result" = lock
