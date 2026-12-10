#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
[[ $# == 1 ]] || usage "$0 NAME"
select_vm "$1"
need flock
lock_vm
require_vm
require_stopped
mkdir -p -- "$ROOT/backups"
backup=$(mktemp -d "$ROOT/backups/$VM-$(date -u +%Y%m%dT%H%M%SZ)-XXXXXXXX")
cleanup() { rm -rf -- "$backup"; }
trap cleanup EXIT
cp -- "$DISK" "$VM_DIR/vm.conf" "$backup/"
trap - EXIT
printf 'Backup saved to %s\n' "$backup"
