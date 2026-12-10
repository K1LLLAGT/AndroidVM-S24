#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
[[ $# == 1 ]] || usage "$0 NAME"
select_vm "$1"
need flock
lock_vm
require_vm
if running; then
    read -r pid < "$PIDFILE"
    printf 'VM %s: running (PID %s)\n' "$VM" "$pid"
    ps -p "$pid" -o pid,pcpu,rss,args || true
else
    printf 'VM %s: stopped\n' "$VM"
fi
printf '\nStorage:\n'
df -h "$VM_DIR"
du -h "$DISK"
printf '\nRecent serial log:\n'
if [[ -f $LOG ]]; then tail -n 30 "$LOG"; else printf 'No log yet.\n'; fi
