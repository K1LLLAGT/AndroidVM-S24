#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

if ! command -v pkg >/dev/null 2>&1; then
    echo "Error: run this script in Termux, where pkg is available." >&2
    exit 1
fi

pkg update
pkg install -y qemu-system-aarch64-headless qemu-utils android-tools socat coreutils util-linux
printf '%s\n' \
    'Packages installed. Run termux-setup-storage only if shared storage access is needed.' \
    'Keep active VM disks in Termux private storage, not shared storage.' \
    'Read docs/guide.md for guest and firmware requirements.'
