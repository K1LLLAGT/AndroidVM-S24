# AndroidVM-S24

A Termux/QEMU manager for a **user-supplied, compatible ARM64 Android 14 VM image**. It provides persistent qcow2 disks, offline snapshots and backups, ADB port forwarding, monitoring, and an S24 Ultra-inspired resource profile.

**Important:** this is not a Samsung emulator or a turnkey Android distribution. Generic QEMU `virt` does not emulate Snapdragon 8 Gen 3, Samsung firmware, GPU, camera, modem, sensors, or a Galaxy identity. The 12 GiB/8-vCPU profile is a resource target, not a CPU model. Resolution, refresh rate, Android 14, Magisk, and ADB require guest support; neither QEMU nor these scripts installs or guarantees them. A stock Samsung image, Android Emulator system image, or GSI is not necessarily bootable on generic QEMU. No Android image, firmware, or Magisk binary is distributed here.

Read [the complete guide](docs/guide.md) before installation, especially the guest compatibility and security sections.

## Quick start

```bash
cd /path/to/AndroidVM-S24
bash scripts/install.sh
# Obtain a legally usable, QEMU virt-compatible ARM64 Android 14 disk and UEFI firmware.
bash scripts/create_vm.sh s24 /absolute/path/to/android-disk.img
# Edit images/s24/vm.conf: set FIRMWARE and suitable RAM/CPU values.
bash scripts/start_vm.sh s24
bash scripts/monitor.sh s24
bash scripts/stop_vm.sh s24
bash scripts/snapshot.sh s24 baseline
bash scripts/restore.sh s24 baseline
bash scripts/backup.sh s24
```

Scripts print usage when invoked with incorrect arguments. Configuration is trusted Bash code: edit it only from trusted sources.
