#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "Required command not found: $1"; }
valid_name() { [[ $1 =~ ^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$ ]] || die "Invalid name: $1"; }
usage() { printf 'Usage: %s\n' "$*" >&2; exit 2; }

select_vm() {
    valid_name "$1"
    VM=$1
    VM_DIR=$ROOT/images/$VM
    DISK=$VM_DIR/disk.qcow2
    PIDFILE=$VM_DIR/qemu.pid
    SOCKET=$VM_DIR/monitor.sock
    LOG=$ROOT/logs/$VM.log
}

lock_vm() {
    mkdir -p -- "$ROOT/images" "$ROOT/logs"
    # Lock outside the VM directory so creation is serialized too.
    exec 9>"$ROOT/images/.$VM.lock"
    flock -w 10 9 || die "Could not lock VM $VM"
}

require_vm() {
    [[ -f $DISK && -f $VM_DIR/vm.conf ]] || die "VM does not exist or is incomplete: $VM"
}

running() {
    local pid
    [[ -f $PIDFILE ]] || return 1
    read -r pid < "$PIDFILE" || return 1
    [[ $pid =~ ^[1-9][0-9]*$ ]] || die "Invalid PID file: $PIDFILE"
    kill -0 "$pid" 2>/dev/null
}

require_stopped() {
    if running; then die "VM $VM is running (or its PID is in use); stop it first"; fi
}

load_config() {
    # The per-VM configuration is deliberately editable, trusted shell code.
    # shellcheck source=../configs/default.conf
    source "$VM_DIR/vm.conf"
    [[ ${RAM_MB:-} =~ ^[1-9][0-9]{0,5}$ && $RAM_MB -ge 256 ]] || die "RAM_MB must be 256..999999, without leading zeroes"
    [[ ${CPUS:-} =~ ^[1-9][0-9]{0,2}$ && $CPUS -le 256 ]] || die "CPUS must be 1..256, without leading zeroes"
    [[ ${ADB_PORT:-} =~ ^[1-9][0-9]{0,4}$ && $ADB_PORT -ge 1024 && $ADB_PORT -le 65535 ]] || die "ADB_PORT must be 1024..65535, without leading zeroes"
    [[ ${VNC_DISPLAY:-} =~ ^(-1|0|[1-9][0-9]{0,4})$ && $VNC_DISPLAY -le 59635 ]] || die "Invalid VNC_DISPLAY"
    [[ ${ACCEL:-} == auto || $ACCEL == kvm || $ACCEL == tcg ]] || die "ACCEL must be auto, kvm, or tcg"
}

monitor_command() {
    [[ -S $SOCKET ]] || die "Monitor socket not available: $SOCKET"
    printf '%s\n' "$1" | timeout 5 socat - "UNIX-CONNECT:$SOCKET"
}
