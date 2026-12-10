#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
[[ $# == 1 || ( $# == 2 && $2 == --force ) ]] || usage "$0 NAME [--force]"
select_vm "$1"
need flock
need socat
need timeout
lock_vm
require_vm
running || die "VM $VM is not running"
if [[ ${2:-} == --force ]]; then
    monitor_command quit >/dev/null
else
    monitor_command system_powerdown >/dev/null
fi
for ((i=0; i<30; i++)); do
    if ! running; then
        rm -f -- "$PIDFILE" "$SOCKET"
        printf 'Stopped %s.\n' "$VM"
        exit 0
    fi
    sleep 1
done
die "VM did not stop; shut down inside the guest or use --force (may lose data)"
