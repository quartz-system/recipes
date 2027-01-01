#!/usr/bin/env bash
# Build a static signed preview directory. The verifier uses the installed key.
set -euo pipefail
cli=${QUARTZ_CLI:-quartz-gem}
case ${1:-} in
    sign) # sign GEM SERIAL NEW_DIRECTORY
        [[ $3 =~ ^[1-9][0-9]*$ && ! -e $4 && ! -L $4 ]]
        work=$(mktemp -d -- "$4.tmp.XXXXXXXX")
        trap 'rm -rf -- "$work"' EXIT
        cp --reflink=auto -- "$2" "$work/Xonotic.gem"
        key=9D6118FE5A43FE78631E1B6493B3718C8175142A
        "$cli" inventory "$work/Xonotic.gem" "$3" |
            gpg --batch --local-user "$key" --compress-algo none -o "$work/Xonotic.inventory.gpg" --sign
        "$cli" audit-inventory "$work/Xonotic.gem" "$work/Xonotic.inventory.gpg"
        chmod 644 "$work"/Xonotic.*
        chmod 755 "$work"
        mv -T -- "$work" "$4"
        ;;
    install|sync)
        action=$1
        export QUARTZ_DEPOT=$2
        shift
        op=$1
        case $op in https://*|/*) ;; *) echo "Use an absolute directory or HTTPS mirror" >&2; exit 2;; esac
        shift
        exec "$cli" "$action" xonotic "$@"
        ;;
    *) echo "Usage: $0 sign GEM SERIAL NEW_DIRECTORY | install RELEASE | sync RELEASE [CHOICES]" >&2; exit 2 ;;
esac
