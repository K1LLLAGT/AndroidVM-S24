#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
[[ $# == 2 ]] || usage "$0 NAME SNAPSHOT"
select_vm "$1"
valid_name "$2"
need flock
need qemu-img
lock_vm
require_vm
require_stopped
qemu-img snapshot -c "$2" "$DISK"
printf 'Created offline snapshot %s for %s.\n' "$2" "$VM"
