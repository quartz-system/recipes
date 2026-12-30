#!/usr/bin/env bash
# Run a trusted local build. Each launch gets a private, exclusively locked profile.
set -euo pipefail
root=$(cd "$(dirname "$0")/../../quartz" && pwd)
gem=$(realpath "${1:-$root/target/Xonotic.gem}")
profile=${2:-$root/target/xonotic-profile.img}
work=$(mktemp -d "$root/target/game.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
if [[ ! -e $profile ]]; then
    "$root/target/debug/proof" fs init-large "$work/profile"
    ln "$work/profile" "$profile"
fi
printf 'out console\ntime monotonic\nassets mounted /\nscreen video 640x480 gpu\ncontrols events capture\nsaves edit /\nsound playback\n' >"$work/game.plan"
printf 'QSESSION 1\ndirectory disk\n1 2\n' >"$work/game.session"
QUARTZ_HOST_GL=1 "$root/../quartz-framework/with-gpu" 640x480 "$root/target/proof/runner" \
    --volume "$profile" --mount "$work/game.session" "$gem" "$work/game.plan" base.tree
