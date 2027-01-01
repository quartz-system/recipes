#!/bin/sh
# Assemble from the locally supplied 0.8.6 distribution. No downloads.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
runner=$here/../../quartz/target/proof/runner
client=${1:?client gem required}
release=${2:?Xonotic release directory required}
output=${3:?destination gem required}
work=$(mktemp -d "$(dirname "$output")/.xonotic.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
"$runner" gem unpack "$client" "$work/app"
mkdir "$work/app/assets" "$work/data" "$work/data/data"
printf "xonotic\nXonotic\n" >"$work/app/desktop"
cp "$here/../../website/store/apps/xonotic/icon.png" "$work/app/icon.png"
cp "$release"/COPYING "$release"/GPL-2 "$release"/GPL-3 "$here/data.sha256" "$work/app/"
cp "$release"/data/*.pk3 "$work/data/data/"
(cd "$work/data" && sha256sum data/*.pk3) >"$work/list"
(cd "$work/app" && sha256sum COPYING GPL-2 GPL-3) >"$work/licenses"
cat "$work/licenses" "$work/list" | cmp - "$here/data.sha256"
python3 "$here/effects.py" "$work/data/data"
"$runner" gem pack "$work/data" "$work/base.chert"
# The mounted tree starts after the Chert envelope.
tail -c +17 "$work/base.chert" >"$work/app/assets/base.tree"
"$runner" gem pack "$work/app" "$output"
