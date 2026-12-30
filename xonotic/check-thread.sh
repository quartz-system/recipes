#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../../quartz"
dir=$(mktemp -d "$PWD/target/thread-check.XXXXXXXX")
trap 'rm -rf -- "$dir"' EXIT
port=$PWD/../ports/darkplaces
(cd "$dir" && GIT_CEILING_DIRECTORIES="${dir%/*}" git apply --include=thread_quartz.c "$port/02-headless.patch")
cc -I"$dir" -std=c11 -Os -ffreestanding -nostdinc -fPIC -fno-plt -fno-stack-protector \
   -isystem "$(cc -print-file-name=include)" -Iuserspace/c -Iuserspace/posix \
   -I"${1:-target/darkplaces-src}" -c ../recipes/xonotic/check-thread.c -o target/dp-thread.o
cargo run --offline -- c "$dir"/dp-thread.gem target/dp-thread.o
cd target/proof
cat "$dir"/dp-thread.gem/assets/lib/{start,module-0} >dp-thread.bin
printf 'out console' >dp-thread.plan
timeout 10 ./runner dp-thread.plan dp-thread.bin
code=0
timeout 10 qemu-system-x86_64 -machine q35 -cpu max -display none -nodefaults -no-reboot \
    -debugcon stdio -device isa-debug-exit,iobase=0xf4,iosize=1 -kernel kernel.boot \
    -initrd dp-thread.plan,dp-thread.bin || code=$?
test "$code" = 1
