# AndroidVM-S24: operator guide

## Executive summary and compatibility

This project manages a single-disk ARM64 QEMU `virt` VM per name, using Termux private storage. It targets Android 14 development with a separately acquired, compatible guest. The default profile requests 12,288 MiB and eight vCPUs; lower these values for most phones. KVM is used only if available and accessible; otherwise QEMU's TCG emulates the CPU. TCG on a phone can be extremely slow, and the host may kill QEMU under memory pressure.

The Galaxy S24 Ultra has a 6.8-inch 1440 × 3120, up-to-120 Hz display, 12 GB RAM and a Snapdragon 8 Gen 3 for Galaxy. These are **reference characteristics**, not devices QEMU can reproduce. In particular, `-cpu max`/`host` is not a Snapdragon model, and a VNC framebuffer is not a physical 6.8-inch screen. Guest display drivers and Android settings determine available resolution and refresh rate; 120 Hz is not guaranteed. Hardware acceleration, camera, cellular, Samsung features, Play certification, and exact device identity are not provided.

**Prerequisites for a bootable guest:** obtain or build an ARM64 Android 14 *full bootable disk* specifically for QEMU's generic `virt` machine, virtio storage/network, the included UEFI boot flow, and optionally virtio GPU/USB input. Obtain matching AArch64 UEFI firmware separately. The guest must include all boot, system, vendor and persistent-data partitions it needs on that disk. The Android Emulator's ranchu images and ordinary GSIs are not drop-in full disks; a device's Samsung firmware is not compatible. This repository neither supplies nor builds that guest, its kernel, firmware, drivers, or Magisk. Verify the provenance and license of every artifact and follow its vendor's instructions. If your guest requires a different boot chain or additional disks, this manager does not support it without adaptation.

## Architecture and startup

```text
Termux shell -> scripts -> per-VM lock -> QEMU ARM64 virt
                   |                       |-- UEFI firmware (read-only input)
                   |                       |-- qcow2 disk (persistent partitions)
                   |                       |-- user network -> loopback ADB forward
                   |                       |-- virtio GPU -> loopback VNC (optional)
                   |                       `-- serial log and private monitor socket
                   `-> qemu-img offline snapshots / independent disk backups
```

`create_vm.sh` converts the supplied disk into a standalone qcow2 disk and copies the default configuration. `start_vm.sh` locks the VM, validates configuration and firmware, selects KVM or TCG, and launches QEMU in the background. Firmware boots the supplied disk; the guest must then initialize its own Android services, network, display and ADB. `stop_vm.sh` asks the guest to power down. Snapshot and backup operations require QEMU to be stopped so they see a consistent disk. All scripts operating on a given VM share a lock. Multiple VMs need distinct ADB and VNC ports and enough host resources.

```text
project/
├── images/       # VM directories: disk.qcow2, vm.conf, PID and monitor socket
├── configs/      # default per-VM configuration
├── logs/         # guest serial logs
├── snapshots/    # reserved; actual snapshots are internal to each qcow2 disk
├── scripts/      # manager scripts and common functions
├── backups/      # independent offline copies
└── docs/         # this guide
```

## Installation

1. Use a current ARM64 Termux installation on an Android ARM64 device. Android's process and memory restrictions still apply; root on the host is not required for TCG. KVM requires an accessible `/dev/kvm`, supported hardware and host kernel permissions. Many Android devices do not expose it even when rooted.
2. In Termux, change into this project and run `bash scripts/install.sh`. It installs `qemu-system-aarch64-headless`, `qemu-utils`, `android-tools`, `socat`, `coreutils` and `util-linux` via `pkg`. If your Termux repository does not offer a package or its QEMU build lacks VNC, use a compatible Termux QEMU build or disable VNC; do not assume every repository has the same feature set.
3. Optional: run `termux-setup-storage` and grant Android's permission to import/export files. Keep the active VM in Termux's private filesystem: shared storage can lack Unix socket, locking, permissions and filesystem semantics required by QEMU. Ensure enough free private storage for a converted disk, snapshots and backups.
4. Supply a trusted compatible guest disk and firmware as described above:

   ```bash
   bash scripts/create_vm.sh s24 /absolute/path/to/guest.img
   ```

   Conversion reads the complete source and its backing chain, so only use trusted images and keep the source and all backing files accessible during conversion. It can take substantial time and space. Do not modify the source while converting it.
5. Edit `images/s24/vm.conf`. Set `FIRMWARE` to the absolute path of the matching UEFI firmware. Configuration is **executed as Bash**, so never use an untrusted config. Set `RAM_MB` and `CPUS` based on available resources. For example, try `RAM_MB=2048` and `CPUS=2` initially if the guest supports it. The default 12 GiB request often exceeds what Android allows a Termux process to allocate.
6. Start and inspect:

   ```bash
   bash scripts/start_vm.sh s24
   bash scripts/monitor.sh s24
   ```

The manager assumes a UEFI image usable with QEMU `-bios`, not a persistent writable firmware variable store. If your guest needs persistent UEFI variables or a custom kernel/ramdisk command line, it requires a different launch configuration.

## Configuration and VM operations

Each VM has an independent `vm.conf`, copied from `configs/default.conf` at creation:

| Variable | Meaning |
| --- | --- |
| `FIRMWARE` | Readable compatible ARM64 UEFI firmware path |
| `RAM_MB` | Guest RAM in MiB, default 12288 |
| `CPUS` | vCPUs, default 8 |
| `ACCEL` | `auto`, `kvm`, or `tcg`; `auto` checks `/dev/kvm` access, not actual KVM usability |
| `ADB_PORT` | Host loopback TCP port forwarded to guest TCP 5555, default 5555 |
| `VNC_DISPLAY` | Loopback VNC display number (TCP port 5900 + number); `-1` disables VNC and the virtual GPU |

QEMU uses a `virt` machine, a virtio qcow2 disk, a virtio user-mode network device, and a virtual xHCI controller with USB tablet. There is no physical USB passthrough. VNC has no authentication in this configuration: other local apps may be able to connect. Disable it if that is unacceptable. Connect only from a trusted local VNC client to `127.0.0.1:5900` for display 0; never forward or expose that port to an untrusted network. The guest must support the virtio GPU and input devices. The manager does not set Android resolution or refresh rate.

```bash
bash scripts/stop_vm.sh s24              # ACPI power request; may not be supported by guest
bash scripts/stop_vm.sh s24 --force      # QEMU quit; abrupt and potentially destructive
bash scripts/snapshot.sh s24 before-test # offline internal qcow2 snapshot
bash scripts/restore.sh s24 before-test  # offline destructive rollback
bash scripts/backup.sh s24               # offline independent disk and config copy
qemu-img snapshot -l images/s24/disk.qcow2  # only while stopped
qemu-img snapshot -d before-test images/s24/disk.qcow2 # only while stopped
```

Snapshots are stored *inside* the qcow2 disk, not in `snapshots/`, and do not protect against disk loss or corruption. They capture disk state only, not running RAM. Names accept letters, digits, `_` and `-`, beginning with a letter or digit. Stop the VM before using `qemu-img` directly, and do not run direct disk operations concurrently with manager commands. Restoring discards changes after the snapshot. Take a separate backup before destructive operations.

Backups contain `disk.qcow2` (including its internal snapshots) and `vm.conf`, but not the external firmware, source image, serial logs or tools. Protect and separately back up the matching firmware and guest build artifacts. To recover, stop the VM, preserve its current directory elsewhere, and copy both backup files into the VM directory; verify the firmware path in `vm.conf`, then start it. Never overwrite a running disk. Check free space first and periodically test a recovery on a separate VM name with different ports.

## ADB and Magisk

The network forward alone **does not enable ADB**. The guest must have a working network and ADB daemon listening on TCP 5555. Enable TCP ADB using the guest build's documented development procedure; production Android images may restrict it. With an appropriately configured guest:

```bash
adb connect 127.0.0.1:5555
adb devices -l
adb -s 127.0.0.1:5555 shell getprop ro.build.version.release
adb -s 127.0.0.1:5555 shell uname -m
adb -s 127.0.0.1:5555 shell su -c id
```

The last command verifies an already installed, authorized root implementation; it does not install root. ADB authorization and the guest's root policy still apply. Local TCP ADB may be reachable by other apps on the host: use only a trusted development host and disable guest TCP ADB when not needed.

For Magisk, follow the [official installation guide](https://topjohnwu.github.io/Magisk/install.html) for the exact Android build and boot layout. In general, obtain the matching original `boot.img` or `init_boot.img`, patch it using the official Magisk app inside an appropriate Android environment, then integrate the patched artifact into the guest disk using the guest build's documented procedure. Boot, authorize the shell's `su` request, and verify with the command above and the Magisk app. Back up first. Dynamic partitions, verified boot, ramdisk location and guest bootloaders differ; blindly flashing a phone's boot image or disabling verification is unsafe and may make the disk unbootable. Some guest builds cannot support Magisk. Never patch or flash the **host** device while setting up this VM.

## Monitoring and logs

`monitor.sh` reports QEMU host process CPU percentage and resident memory (RSS in KiB), disk filesystem capacity, allocated qcow2 space, and the last 30 serial-log lines. CPU is host process usage, not per-vCPU guest utilization; RSS is not total guest memory usage. When ADB is available, `adb -s 127.0.0.1:5555 shell top -n 1`, `... shell cat /proc/meminfo`, and `... shell df -h` provide guest-side data. `logs/NAME.log` is guest serial output, if the guest writes to the configured serial device; use `adb logcat` for Android logs. Logs may contain secrets or personal data; rotate or delete them when the VM is stopped and protect any exported logs.

## Security and backup practices

* Root bypasses guest app isolation and raises the impact of compromise. Use disposable test data and never place production credentials in a research VM.
* QEMU is not a complete security boundary against a hostile guest; keep QEMU and Termux updated and do not run untrusted images. User networking is not a firewall. Do not expose VNC, ADB, or the monitor socket.
* Active images, configs, logs and backups are created with restrictive permissions in private storage. Android device encryption and Termux sandboxing are not substitutes for independently encrypted, access-controlled off-device backups. `vm.conf` is executable shell code.
* Stop the guest cleanly and perform independent backups regularly; snapshots share the disk's failure domain. Securely dispose of old backups and test recovery. Backups can contain guest secrets and personal data.
* Do not rely on the scripts' advisory locks if manipulating disks or QEMU outside this framework. Avoid running multiple managers or external QEMU processes against the same disk.

## Troubleshooting and performance

* **QEMU fails immediately:** check the terminal error and `logs/NAME.log`; verify firmware, disk format, ports, available memory, and `qemu-system-aarch64 --version`. A busy ADB/VNC port requires a different per-VM port. The project path must be short enough for a Unix socket and cannot contain commas or newlines.
* **KVM unavailable or fails:** check `/dev/kvm` permissions and host support. Access alone does not ensure the KVM ioctl works. Set `ACCEL=tcg` explicitly if initialization fails; TCG can be much slower.
* **Firmware starts but Android does not:** use a disk built for generic ARM64 `virt`, matching UEFI and virtio drivers. Inspect serial output. Android Emulator system images, GSIs and Samsung images need different boot machinery and cannot be assumed to boot here.
* **No display/ADB:** confirm guest drivers, network and TCP ADB service, correct forwarded port and authorization. VNC and ADB are separate. A black screen may be a boot or graphics-driver failure. Start with `VNC_DISPLAY=-1` for serial-only debugging.
* **Stop times out:** the guest may not handle ACPI shutdown. Shut down from within Android or ADB, then retry; use `--force` only if necessary. A stale PID reused by another process can conservatively block operations: check it manually before removing `images/NAME/qemu.pid` while the VM is definitely stopped.
* **No space or snapshot failure:** `df -h` and `du -h` reveal capacity and allocated size. Snapshots grow with changed blocks; delete unneeded snapshots offline and maintain separate backups. qcow2 deletion does not necessarily return space to the filesystem. Use guest-supported trimming and offline conversion only with tested backups.
* **Slow or killed process:** reduce RAM and vCPUs, close other apps, prevent host sleep only according to your device's power policy, and avoid overcommitting. KVM can improve performance when actually supported. There is no guarantee of usable performance under TCG or Android background-process limits.
