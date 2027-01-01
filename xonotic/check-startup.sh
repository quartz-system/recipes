#!/usr/bin/env bash
# Compare early startup on both hosts. A passing check does not imply gameplay.
set -eu
gem=$(realpath "${1:?pass the assembled Xonotic.gem}")
cd "$(dirname "$0")/../../quartz"
work=$(mktemp -d "$PWD/target/xonotic.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
if [[ ${QUARTZ_HOST_GL:-0} == 1 ]]; then
    proof=target/debug/proof
    "$proof" fs init-large "$work/profile"
    "$proof" fs --linux mkdir "$work/profile" data
    printf 'name QuartzCheck\nbgmvolume 0.4\ndefer 1 "cd loop also-t"\ndefer 10 "cd info; echo QEXIT; quit"\n' >"$work/autoexec.cfg"
    "$proof" fs --linux write "$work/profile" data/autoexec.cfg "$work/autoexec.cfg"
    timeout 105 ../recipes/xonotic/run-linux.sh "$gem" "$work/profile" >"$work/linux.log" 2>&1 || {
        tail -40 "$work/linux.log"
        exit 1
    }
    cat "$work/linux.log"
    grep -q 'Currently looping track' "$work/linux.log"
    grep -q '^QEXIT' "$work/linux.log"
    grep -q 'Saving command history' "$work/linux.log"
    "$proof" fs --linux read "$work/profile" data/config.cfg "$work/config.cfg"
    grep -q '"_cl_name" "QuartzCheck"' "$work/config.cfg"
    grep -q 'Using GL32 rendering path' "$work/linux.log"
    grep -q 'menu: program loaded' "$work/linux.log"
    grep -q 'Quartz GL frame 60 varied=true' "$work/linux.log"
    echo 'PASS Linux host GL startup, frame 60, music state, clean exit and saved profile'
    exit 0
fi
target/debug/proof fs init-large "$work/profile" >"$work/build.log"
printf 'out console\ntime monotonic\nassets mounted /\nscreen video 640x480 gpu\ncontrols events capture\n' >"$work/native.plan"
cp "$work/native.plan" "$work/linux.plan"
echo 'saves edit /' >>"$work/linux.plan"
printf 'QSESSION 1\ndirectory disk\n1 2\n' >"$work/linux.session"
printf 'QSESSION 1\ndirectory disk\nlaunch /\nmount base.tree' >"$work/native.session"
cp --reflink=auto "$gem" "$work/game.img"
truncate -s %512 "$work/game.img"
linux=0
timeout 60 ../quartz-framework/with-gpu 640x480 target/proof/runner --volume "$work/profile" \
    --mount "$work/linux.session" "$gem" "$work/linux.plan" base.tree >"$work/linux.log" 2>&1 || linux=$?
native=0
timeout 60 qemu-system-x86_64 -machine q35 -accel kvm -cpu host -m 256 -display gtk,gl=on \
    -nodefaults -no-reboot -debugcon stdio -device isa-debug-exit,iobase=0xf4,iosize=1 \
    -kernel target/proof/kernel.boot -initrd "$work/native.session,$work/native.plan" \
    -drive "file=$work/game.img,if=none,format=raw,id=data,snapshot=on" \
    -device virtio-blk-pci,drive=data,disable-legacy=on -device virtio-gpu-gl-pci \
    >"$work/native.log" 2>&1 || native=$?
for host in linux native; do
    grep '^execing ' "$work/$host.log" >"$work/$host.scripts" || true
    tail -7 "$work/$host.log"
    grep -qx 'execing quake.rc' "$work/$host.scripts"
    grep -qx 'execing post-config.cfg' "$work/$host.scripts"
    grep -Fq 'Engine Error: OpenGL driver/hardware supports version 1.1 but 3.2 is the minimum' "$work/$host.log"
done
diff -u "$work/linux.scripts" "$work/native.scripts"
test "$linux" = 1 && test "$native" = 3 || exit 1
echo "PASS matching startup through the GL version check ($(wc -l <"$work/native.scripts") scripts). Gameplay blocked."
