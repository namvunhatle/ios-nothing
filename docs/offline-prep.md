# Offline groundwork

What was done without the phone, and how to reproduce it. Everything under `refs/` on the build Mac
is working material and is never committed.

## Sources

| What | Where | Kept at |
| --- | --- | --- |
| Nothing OS 5.0 images (`Metroid_C5.0-260924-2115`) | Nothing Archive GitHub release: `Metroid_C5.0-260924-2115-image-boot.7z` (31,987,877 B), `…-image-firmware.7z` (118,916,566 B), `…-hash.sha256` | `refs/` (boot images verified against the SHA-256 list) |
| Nothing OS 5.0 full OTA | `https://android.googleapis.com/packages/ota-api/package/a557ce052fc25faeb74aa2c44235ba3b4901222f.zip` (7,705,325,772 B; archive.org mirror) | `refs/Metroid_C5.0-260924-2115.zip` (download in progress at time of writing; SHA-256 to be recorded — never committed) |
| NothingOSS kernel source, branch `sm8735/v/mr` | `https://github.com/NothingOSS/android_kernel_msm-6.6_nothing_sm8735` (GPL-2.0) | sparse clone `refs/nothing-kernel` (dts, configs, clk/pinctrl/touchscreen drivers) — never committed |
| Kernel/port reference | `https://github.com/namvunhatle/ios-hyper` (fork of `melvincarroz/ios-hyper`) | `ios-hyper/` on the Mac, `~/work/ios-hyper` in the build VM — never committed |
| Nothing Archive firmware index | `https://github.com/spike0en/nothing_archive` → `website/docs/firmware.md` | reference only |

## Offline extraction pipeline (worked without the phone)

```sh
# 1. boot/vbmeta/dtbo images and firmware partitions
bsdtar -xf refs/Metroid_C5.0-260924-2115-image-boot.7z -C refs/boot-out
bsdtar -xf refs/Metroid_C5.0-260924-2115-image-firmware.7z -C refs/fw-out
(cd refs/boot-out && shasum -a 256 boot.img dtbo.img init_boot.img vbmeta.img vendor_boot.img)  # matches hash list

# 2. base Tuna DTB out of vendor_boot.img (vendor_boot header v4: ramdisk, DTB, table, bootconfig)
#    the DTB section is 19 concatenated FDTs back to back; #16 is "Qualcomm Technologies, Inc. Tuna SoC" (496,557 B)

# 3. dtbo.img: dt_table_header (32 B) + 149 entries of 32 B; overlay #145 is "Tuna QRD" (board-id 0x0b 0x00),
#    the retail Nothing layout (focaltech,fts_ts + Nothing,matrix_leds_spi)

# 4. merge base + overlay and decompile
fdtoverlay -i refs/vb-dtbs/16.dtb -o refs/metroid-merged.dtb refs/dtbo/145.dtb
dtc -f -q -I dtb -O dts refs/metroid-merged.dtb -o refs/phone.dts        # 36,075 lines

# 5. device package from the merged tree, then hand corrections (clock offsets, TLMM, domain-cores)
python3 tools/boards.py new metroid --soc sm8735 --dts ../refs/phone.dts --description "Nothing Phone (3)"
python3 tools/boards.py check                # 3 boards, 3 SoCs: ok (with the corrected package in place)
python3 tools/boards.py compare metroid --dts ../refs/phone.dts
```

## Linux build machine (Apple Silicon Mac)

Created with OrbStack:

```sh
orb create --cpus 6 --memory 16G --disk 85G ubuntu:26.04 ios-nothing-build
```

- Ubuntu 26.04 (resolute), arm64, 9 visible CPUs, 16 GB RAM, ~102 GB free in the VM.
- The Mac's home directory is mounted inside the VM at `~`, so `~/ios-nothing`
  is visible from both sides. `~/work/ios-hyper` in the VM is a separate Linux clone.

Packages installed inside the VM:

```sh
sudo apt-get update
sudo apt-get install -y git curl ca-certificates python3 python3-venv python3-pip \
  make clang lld llvm cmake ninja-build bison flex zstd xz-utils p7zip-full unzip \
  rsync golang-go binutils-aarch64-linux-gnu libssl-dev adb fastboot build-essential \
  file wget cpio kmod bc device-tree-compiler libelf-dev libncurses-dev \
  perl fakeroot libtinfo6 patchelf libxml2-16 libxml2-dev zip
```

Versions seen: clang 21.1.8, Go 1.26.8, dtc 1.7.2, Python 3.14.4.

### theos (installed)

`~/theos` with `toolchain/linux/iphone` (aarch64 Linux LLVM toolchain from L1ghtmann/llvm-project)
and `sdks/iPhoneOS16.5.sdk` are present.

Ubuntu 26.04 quirk: the official `install-theos` script installs a `libxml2` package that was renamed
(`libxml2-16`); the script was patched on the fly (`libxml2` → `libxml2-16`) for the dependency line.

### `make check` on ARM64 Linux (first run, 6m55s)

Ran in `~/work/ios-hyper` (`make check`: lint, boards-check, kconfig-check,
docs-check, host tests). 184 test sections ran. Result: **exit 2**, caused by three things:

| Failing item | What happened | Note |
| --- | --- | --- |
| `touch_fts_thread_test` → `bring_up_fails` | Expected log `touchscreen unavailable`, got the "given up" sequence ending in "no application ID 0x5652 ... no firmware is flashed" | Needs a look: may be an ARM64 / 64-bit-format or timing difference in the test expectation |
| `rpmh_test` → `no_answer` | Took 5988 ms, test wants 150 ms … 5 s ("after about a fifth of a second") | Likely timing under sanitizers on ARM64; to rerun alone |
| `mutate.sh` (on `example_led.c`) | Exited non-zero; the script's own output was not captured before the log's end | To rerun by hand; may need a tool not installed in the VM |

Also: the aarch64 half of the driver tests was **skipped** (`no aarch64-linux-gnu-gcc or qemu-aarch64`);
`gcc-aarch64-linux-gnu` and `qemu-user` still need installing.

### Loader build check on ARM64 Linux

With the `metroid` package copied into `arch/arm64/boot/dts/metroid/`, `arch/arm64/boot/build.sh` in
the VM produces `loader.efi` (462,848 bytes) with clang/lld. `build/boards/platforms.h` still lists
only `popsicle` and `qemu-virt`: that table is filled from boards that have a `loader { }` section,
and `metroid` has none yet (framebuffer base etc. are unknown until the UEFI/loader runs on the phone
or the live device tree is read). The build itself is clean on ARM64.

### Still to install / fetch

- `qemu-user` and `gcc-aarch64-linux-gnu` — installing (for the aarch64 test runs)
- Rust 1.99.1 with target `aarch64-apple-ios` — installing via rustup (minimal profile)
- `ipsw` 3.1.746+
- the iOS 27.0 (24A437) `iPhone12,1` IPSW — downloading (10,706,997,265 bytes, SHA-256
  `e6975490354ada847d76141b15b6e397828f737266f47cc04f7da57fe3ee904f`, SHA-1
  `e1d587a03d38ea8592468fb668551d1097415fa3`) from
  `https://updates.cdn-apple.com/2026FallFCS/d47bac10-cddf-4f79-a014-411e2fea1fdb/iPhone12,1_27.0_24A437_Restore.ipsw`
  into `refs/` (never committed)

### Phone UEFI unpacked offline

`python3 tools/ios-hyper/phone/uefi-extract.py refs/fw-out/uefi.img refs/uefi-extracted` works on the
stock `uefi.img`: 175 files (12 MB) → `refs/uefi-extracted/{QcomPkg,ArmPkg,EmbeddedPkg,FatPkg,MdeModulePkg,RawFiles}`
(never committed). Details in [uefi.md](uefi.md).

## Reproducibility notes

- All boot/firmware images extracted so far matched the SHA-256 values in
  `Metroid_C5.0-260924-2115-hash.sha256` published with the Nothing Archive release.
- The full OTA's SHA-256 is recorded here once its download completes.
- `docs/hardware.md` records every hardware fact and which file it came from.
