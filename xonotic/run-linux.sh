#!/usr/bin/env bash
# Run a trusted local build. Each launch gets a private, exclusively locked profile.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
if [[ -f $here/recipe.mica && -z ${QUARTZ_LIB:-} ]]; then
    state=$here/../../quartz/target
    lib=$state/proof
    gpu=$here/../../quartz-framework/with-gpu
    default=$state/Xonotic.gem
else
    state=${XDG_DATA_HOME:-$HOME/.local/share}/quartz/xonotic
    lib=${QUARTZ_LIB:-$HOME/.local/lib/quartz}
    if [[ ! -x $lib/runner ]]; then lib=/usr/lib/quartz; fi
    gpu=$lib/with-gpu
    default=$PWD/Xonotic.gem
    mkdir -p -- "$state"
fi
[[ -x $lib/runner && -x $gpu ]] || { echo 'Install the quartz framework first.' >&2; exit 1; }
url=
peer=
maps=
mode=${1:-}
case "$mode" in
    --match|--benchmark|--soak|--online) shift ;;
    --connect)
        peer=${2:?expected IPv4:port or [IPv6]:port}
        [[ $peer =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}:[0-9]{1,5}$ || $peer =~ ^\[[a-fA-F0-9:]+\]:[0-9]{1,5}$ ]] || exit 2
        shift 2 ;;
    *) mode=menu ;;
esac
if [[ ${1:-} == --maps ]]; then
    [[ $mode == --online || $mode == --connect ]] || exit 2
    maps=${2:?expected map catalog}
    shift 2
elif [[ ${1:-} == --map ]]; then
    [[ $mode == --online || $mode == --connect ]] || exit 2
    url=${2:?expected map URL}
    digest=${3:?expected SHA-256}
    shift 3
fi
gem=$(realpath "${1:-$default}")
profile=${2:-$state/xonotic-profile.img}
size=${QUARTZ_SIZE:-$(python3 "$here/display.py")}
[[ $size =~ ^([0-9]{3,4})x([0-9]{3,4})$ ]] && (( 10#${BASH_REMATCH[1]} >= 320 && 10#${BASH_REMATCH[1]} <= 8192 && 10#${BASH_REMATCH[2]} >= 200 && 10#${BASH_REMATCH[2]} <= 8192 )) || exit 2
work=$(mktemp -d "$state/game.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
runner=$lib/runner
if [[ $mode == --match || $mode == --benchmark || $mode == --soak ]]; then
    profile=$work/match.img
elif [[ ${QUARTZ_MATCH_CHECK:-0} == 1 ]]; then
    profile=${2:-$work/match.img}
    [[ ! -e $profile ]] || exit 2
elif [[ $mode != menu ]]; then
    profile=${2:-$state/xonotic-multiplayer.img}
fi
exec 9>"$profile.lock"
flock -n 9 || { echo "Profile in use" >&2; exit 1; }
if [[ ! -e $profile ]]; then
    "$runner" profile init "$profile" data
fi
write_file() {
    printf 'QSESSION 1\ndirectory disk\n1 2 3 4' >"$work/session"
    printf 'writer edit /\nrequest 1\ninput 2\ndisplay console' >"$work/plan"
    printf '\002%s' "$1" >"$work/request"
    "$runner" --volume "$profile" "$work/session" "$lib/folder.gem" "$work/plan" "$work/request" "$2"
}
if [[ -n $url ]]; then
    name=$(python3 "$here/map.py" "$url" "$digest" "$work/map.pk3")
    write_file "data/$name" "$work/map.pk3"
fi
if [[ $mode != menu ]]; then
    # Offline bot sessions have no stats upload grant.
    printf 'g_playerstats_gamereport_uri ""\n' >"$work/autoexec.cfg"
    if [[ ${QUARTZ_MATCH_CHECK:-0} == 1 ]]; then printf 'name QuartzPlayer\n' >>"$work/autoexec.cfg"; fi
    if [[ $mode == --online ]]; then
        python3 "$here/masters.py" >"$work/directory"
        read -r QUARTZ_UDP_PEERS <"$work/directory"
        export QUARTZ_UDP_PEERS
        tail -n +2 "$work/directory"
        if [[ ${QUARTZ_MATCH_CHECK:-0} == 1 ]]; then
            printf 'net_slist_debug 1\ndefer 2 "net_slist"\ndefer 28 "quit"\n'
        fi
    elif [[ $mode == --connect ]]; then
        printf 'connect %s\n' "$peer"
        if [[ ${QUARTZ_MATCH_CHECK:-0} == 1 ]]; then
            printf 'defer 50 "cmd join"\ndefer 85 "status; quit"\n'
        fi
    elif [[ $mode == --soak ]]; then
        export QUARTZ_FRAME_STATS=1
        printf 'name QuartzCheck\nbot_number 2\nmap stormkeep\ndefer 50 "cd info; map fuse"\ndefer 115 "cd info; status; quit"\n'
    elif [[ $mode == --benchmark ]]; then
        export QUARTZ_FRAME_STATS=1
        printf 'name QuartzCheck\ncl_maxidlefps 120\ncl_maxfps 120\nbot_number 2\nmap stormkeep\ndefer 75 "cd info; quit"\n'
    else
        printf 'name Player\nbot_number 2\nmap stormkeep\n'
    fi >>"$work/autoexec.cfg"
    # Xonotic executes autoexec/*.cfg before the player's own autoexec.cfg.
    if ! write_file data/autoexec/quartz.cfg "$work/autoexec.cfg"; then
        printf 'writer edit /\nrequest 1\ndisplay console' >"$work/plan"
        printf '\003data/autoexec' >"$work/request"
        "$runner" --volume "$profile" "$work/session" "$lib/folder.gem" "$work/plan" "$work/request" "$work/request"
        write_file data/autoexec/quartz.cfg "$work/autoexec.cfg"
    fi
fi
printf 'out console\ntime monotonic\nassets mounted /\nscreen video %s gpu\ncontrols events capture\nsaves edit /\nsound playback\n' "$size" >"$work/game.plan"
if [[ $mode == --online ]]; then
    printf 'udp udp-list\n' >>"$work/game.plan"
elif [[ $mode == --connect ]]; then
    printf 'udp udp %s\n' "$peer" >>"$work/game.plan"
fi
printf 'QSESSION 1\ndirectory disk\n1 2\n' >"$work/game.session"
unset QUARTZ_IMPORT_HELPER QUARTZ_MAP_CATALOG
if [[ -n $maps ]]; then
    export QUARTZ_IMPORT_HELPER="$here/map.py" QUARTZ_MAP_CATALOG="$work/catalog"
    cp -- "$maps" "$work/catalog"
    python3 "$here/map.py" approve "$work/catalog" >"$work/approved"
else
    printf '\n' >"$work/approved"
fi
if [[ $mode == --online || $mode == --connect ]]; then
    write_file data/quartz-maps.txt "$work/approved"
fi
export QUARTZ_APP_TITLE=Xonotic QUARTZ_APP_CURSOR=1 QUARTZ_HEAP_MIB=1536 QUARTZ_LOAD_SECONDS=120 QUARTZ_HOST_GL=1
"$gpu" "$size" "$runner" \
    --volume "$profile" --mount "$work/game.session" "$gem" "$work/game.plan" base.tree
