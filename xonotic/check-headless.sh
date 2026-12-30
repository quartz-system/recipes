#!/bin/sh
# recipes/check has already built and verified the gem.
set -eu
work=${1:?pass the recipe check workspace}
disk=$work/disk
proof=target/debug/proof
printf 'out console\ntime monotonic\nassets view game\n' >"$work/head.plan"
printf 'QSESSION 1\ndirectory disk\nexec darkplaces.gem\n@1 1\n' >"$work/head.session"
{
    echo 'echo QUARTZ-SCRIPT-OK'
    for i in 1 2 3 4 5 6 7 8 9 10 11 12; do echo wait; done
    echo 'echo QUARTZ-FRAMES-OK'
    echo quit
} >"$work/quake.rc"
# Stage on the host so the large copy does not consume the guest deadline.
stage() { "$proof" fs --linux "$@" >>"$work/log"; }
stage write "$disk" darkplaces.gem "$work/darkplaces.gem"
stage mkdir "$disk" game
stage mkdir "$disk" game/data
stage write "$disk" game/data/quake.rc "$work/quake.rc"
for host in linux native; do
    set --
    if [ "$host" = linux ]; then set -- --linux; fi
    log=$work/$host.log
    "$proof" fs "$@" session "$disk" "$work/head.session" "$work/head.plan" >"$log"
    grep -q 'execing quake.rc' "$log"
    grep -q QUARTZ-SCRIPT-OK "$log"
    grep -q QUARTZ-FRAMES-OK "$log"
    grep -Eq 'QUARTZ-SHUTDOWN frames=([3-9]|[1-9][0-9]+)$' "$log"
    echo "PASS packed DarkPlaces on $host with scoped configuration, frame loop and clean shutdown"
done
