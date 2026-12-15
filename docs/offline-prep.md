# Offline groundwork

What was done without the phone, and how to reproduce it.

## Sources

| What | Where | Kept at |
| --- | --- | --- |
| Nothing OS 5.0 full OTA (`Metroid_C5.0-260924-2115`) | Nothing Archive index → Google OTA URL `https://android.googleapis.com/packages/ota-api/package/a557ce052fc25faeb74aa2c44235ba3b4901222f.zip` (7,705,325,772 bytes; mirror on archive.org) | `refs/Metroid_C5.0-260924-2115.zip` (never committed) |
| NothingOSS kernel source, branch `sm8735/v/mr` | `https://github.com/NothingOSS/android_kernel_msm-6.6_nothing_sm8735` (GPL-2.0) | sparse clone at `refs/nothing-kernel` (never committed) |
| Kernel/port reference | `https://github.com/namvunhatle/ios-hyper` (fork of `melvincarroz/ios-hyper`) | `ios-hyper/` (never committed) |
| Nothing Archive firmware index | `https://github.com/spike0en/nothing_archive` → `website/docs/firmware.md` | reference only |

## Linux build machine (Apple Silicon Mac)

Created with OrbStack:

```sh
orb create --cpus 6 --memory 16G --disk 85G ubuntu:26.04 ios-nothing-build
```

- Ubuntu 26.04 (resolute), arm64, 9 visible CPUs, 16 GB RAM, ~100 GB free.
- The Mac's home directory is mounted inside the VM at `~`, so
  checkouts under `~/ios-nothing` are visible from both sides.

Packages installed inside the VM:

```sh
sudo apt-get update
sudo apt-get install -y git curl ca-certificates python3 python3-venv python3-pip \
  make clang lld llvm cmake ninja-build bison flex zstd xz-utils p7zip-full unzip \
  rsync golang-go binutils-aarch64-linux-gnu libssl-dev adb fastboot build-essential \
  file wget cpio kmod bc device-tree-compiler libelf-dev libncurses-dev
```

Still to install (per ios-hyper's guide):

- theos + `iPhoneOS16.5.sdk` (in `~/theos`)
- Rust 1.99.1 with target `aarch64-apple-ios`
- `ipsw` 3.1.746 or newer (linux arm64 release)
- the iOS 27.0 (24A437) `iPhone12,1` IPSW (about 10 GB, not committed)

## Reproducibility notes

- The OTA zip is 7,705,325,772 bytes. Record its SHA-256 after download and
  compare with the published manifest where available.
- `docs/hardware.md` records every hardware fact and which file it came from.
