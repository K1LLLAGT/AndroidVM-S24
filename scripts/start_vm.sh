#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
[[ $# == 1 ]] || usage "$0 NAME"
select_vm "$1"
need flock
need qemu-system-aarch64
lock_vm
require_vm
require_stopped
load_config
[[ -n ${FIRMWARE:-} && -f $FIRMWARE && -r $FIRMWARE ]] || die "Set FIRMWARE to a readable ARM64 UEFI firmware file in $VM_DIR/vm.conf"
[[ $ROOT != *','* && $ROOT != *$'\n'* ]] || die "Project path cannot contain commas or newlines"
[[ ${#SOCKET} -lt 100 ]] || die "Project path is too long for the monitor socket; move it to a shorter path"

accel=$ACCEL
if [[ $accel == auto ]]; then
    if [[ -r /dev/kvm && -w /dev/kvm ]]; then accel=kvm; else accel=tcg; fi
fi
if [[ $accel == kvm ]]; then
    [[ -r /dev/kvm && -w /dev/kvm ]] || die "KVM requested but /dev/kvm is inaccessible"
    cpu=host
else
    cpu=max
fi
rm -f -- "$PIDFILE" "$SOCKET"
display=(-display none)
if (( VNC_DISPLAY >= 0 )); then
    display+=(-vnc "127.0.0.1:$VNC_DISPLAY" -device virtio-gpu-pci)
fi
printf 'Starting %s with %s acceleration; serial log: %s\n' "$VM" "$accel" "$LOG"
qemu-system-aarch64 \
    -machine "virt,accel=$accel" -cpu "$cpu" -smp "$CPUS" -m "$RAM_MB" \
    -bios "$FIRMWARE" \
    -drive "file=$DISK,if=virtio,format=qcow2" \
    -netdev "user,id=net0,hostfwd=tcp:127.0.0.1:$ADB_PORT-:5555" \
    -device virtio-net-pci,netdev=net0 \
    -device qemu-xhci -device usb-tablet \
    "${display[@]}" -serial "file:$LOG" \
    -monitor "unix:$SOCKET,server=on,wait=off" \
    -pidfile "$PIDFILE" -daemonize 9>&-
running || die "QEMU did not remain running; inspect $LOG"
printf 'Started %s. ADB forward: 127.0.0.1:%s -> guest:5555.\n' "$VM" "$ADB_PORT"
