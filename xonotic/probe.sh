#!/usr/bin/env bash
# Check the pinned video adapter without maintaining a second engine build.
set -eu
cd "$(dirname "$0")/../../quartz"
if [[ ${HEADLESS:-0} == 1 ]]; then exec ../recipes/check --darkplaces; fi
src=${1:-$PWD/target/darkplaces-src}
dir=$(mktemp -d "$PWD/target/input.XXXXXXXX")
trap 'rm -rf -- "$dir"' EXIT
port=$PWD/../ports/darkplaces
(cd "$dir" && GIT_CEILING_DIRECTORIES="${dir%/*}" git apply --include=vid_quartz.c "$port/03-client.patch")
cc -Iuserspace/c -Iuserspace/posix -I"$dir" -I"$src" -U__linux__ -U__linux -Ulinux -U__unix__ -U__unix \
   -ffunction-sections -fdata-sections -Wl,--gc-sections -Os ../recipes/xonotic/check-input.c -o "$dir/input"
"$dir/input"
echo 'PASS DarkPlaces keyboard, relative motion, capture, focus loss, menu bounds and close'
