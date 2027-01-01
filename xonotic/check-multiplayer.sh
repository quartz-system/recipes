#!/usr/bin/env bash
# Use an isolated network even for the stock server, which normally contacts online services.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
server=$(realpath "${1:?supply the local Xonotic release directory}")
gem=$(realpath "${2:-$here/../../quartz/target/Xonotic.gem}")
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
unshare -Urn bash -eu -s -- "$here" "$server" "$gem" "$work" <<'TEST'
here=$1 server=$2 gem=$3 work=$4
ip link set lo up
ip addr add 192.0.2.42/32 dev lo
server_args=()
client_args=()
if [[ ${QUARTZ_TEST_MAP:-0} == 1 ]]; then
    mkdir -p "$work/server/data"
    # A missing pack requirement exercises the real protocol without playing the fixture.
    python3 - "$work/server/data/quartz-test.pk3" <<'PYTHON'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w") as z:
    z.writestr("maps/quartz-test.bsp", b"fixture only")
PYTHON
    python3 -m http.server 8080 -b 127.0.0.1 -d "$work/server/data" >"$work/http.log" 2>&1 &
    http=$!
    digest=$(sha256sum "$work/server/data/quartz-test.pk3" | cut -d' ' -f1)
    echo "$digest http://127.0.0.1:8080/quartz-test.pk3" >"$work/maps"
    server_args=(+sv_curl_defaulturl http://127.0.0.1:8080/ +sv_curl_serverpackages maps/quartz-test.bsp)
    client_args=(--maps "$work/maps")
fi
"$server/xonotic-linux64-dedicated" -basedir "$server" -userdir "$work/server" \
    +net_address 192.0.2.42 +net_address_ipv6 '[::1]' +port 26392 +sv_public -1 \
    +sv_timeout 180 +sv_connecttimeout 180 +bot_number 2 "${server_args[@]}" +map stormkeep >"$work/server.log" 2>&1 &
pid=$!
trap 'kill "$pid" ${http:-} 2>/dev/null || true; tail -16 "$work/server.log"' EXIT
export QUARTZ_MATCH_CHECK=1 QUARTZ_FRAME_STATS=1
peer=${QUARTZ_TEST_PEER:-192.0.2.42:26392}
timeout 260 "$here/run-linux.sh" --connect "$peer" "${client_args[@]}" "$gem" "$work/profile" >"$work/client.log" 2>&1 || {
    tail -25 "$work/client.log"
    exit 1
}
if [[ $peer == '[::1]:26392' ]]; then peer='[0:0:0:0:0:0:0:1]:26392'; fi
grep -F "Connection established to $peer" "$work/client.log"
if [[ ${QUARTZ_TEST_MAP:-0} == 1 ]]; then
    grep -F 'Mounted approved map' "$work/client.log"
    proof=$here/../../quartz/target/proof
    printf 'QSESSION 1\ndirectory disk\n1 2 3 4' >"$work/session"
    printf 'root view /\nrequest 1\ndisplay console' >"$work/plan"
    printf '\001data/%s.pk3' "$digest" >"$work/request"
    "$proof/runner" --volume "$work/profile" "$work/session" "$proof/folder.gem" \
        "$work/plan" "$work/request" "$work/request" | cmp - "$work/server/data/quartz-test.pk3"
    test "$(grep -c 'GET /quartz-test.pk3' "$work/http.log")" = 1
    test "$(grep -Fc "Connection established to $peer" "$work/client.log")" = 1
fi
grep -E 'QuartzPlayer.*is now playing' "$work/server.log"
grep -F 'Disconnected' "$work/client.log"
sed -n '/is now playing/,$p' "$work/client.log" | python3 "$here/frames.py"
TEST
