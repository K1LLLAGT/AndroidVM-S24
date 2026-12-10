#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
[[ $# == 2 ]] || usage "$0 NAME SOURCE_DISK"
select_vm "$1"
source_disk=$2
[[ -f $source_disk && -r $source_disk ]] || die "Source disk is not readable: $source_disk"
need qemu-img
need flock
lock_vm
[[ ! -e $VM_DIR ]] || die "VM already exists: $VM"
mkdir -m 700 -- "$VM_DIR"
cleanup() { rm -rf -- "$VM_DIR"; }
trap cleanup EXIT
# Conversion makes a standalone qcow2 copy, including any source backing chain.
qemu-img convert -O qcow2 -- "$source_disk" "$DISK"
cp -- "$ROOT/configs/default.conf" "$VM_DIR/vm.conf"
trap - EXIT
printf 'Created %s. Edit %s before starting.\n' "$VM" "$VM_DIR/vm.conf"
