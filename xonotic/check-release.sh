#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../quartz"
../quartz-framework/installer/check-inventory
if [[ $# == 1 ]];then
    tmp=$(mktemp -d)
    trap 'rm -rf -- "$tmp"' EXIT
    target/proof/quartz-install stage "$tmp/lib"
    "$tmp/lib/gem" audit-inventory "$1" "$tmp/lib/Xonotic.inventory.gpg"
fi
