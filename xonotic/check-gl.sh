#!/usr/bin/env bash
# Audit the current runtime archive before linking removes unused functions.
set -euo pipefail
root=$(cd "$(dirname "$0")/../../quartz" && pwd)
src=${1:-$root/target/darkplaces-src}
lib="$root/target/proof/crt/release/libquartz_crt.a"
export LC_ALL=C
required=$(sed -n 's/.*{"core", "\(gl[A-Za-z0-9_]*\)".*/\1/p' "$src/vid_shared.c" | sort -u)
provided=$(nm -g --defined-only "$lib" | awk '$2=="T" && $3~/^gl[A-Z]/ {print $3}' | sort -u)
[[ -n "$required" && -n "$provided" ]]
# Only count symbols that the client actually exposes to GL_InitFunctions.
bound=$(sed -n 's/^+    PROC(\(gl[A-Za-z0-9_]*\));$/\1/p' "$root/../ports/darkplaces/03-client.patch" | sort -u)
[[ -n "$bound" ]]
available=$(comm -12 <(echo "$provided") <(echo "$bound"))
missing=$(comm -23 - <<<"$required" <(echo "$available"))
total=$(wc -l <<<"$required")
count=$(grep -c '^gl' <<<"$missing" || true)
echo "$((total-count))/$total DarkPlaces core names bound (symbol check only)"
if ((count)); then
    echo "$missing"
    exit 1
fi
