# Offline groundwork

What was done without the phone, and how to reproduce it. Everything under `refs/` on the build Mac
is working material and is never committed.

## Sources

| What | Where | Kept at |
| --- | --- | --- |
| Nothing OS 5.0 images (`Metroid_C5.0-260924-2115`) | Nothing Archive GitHub release: `Metroid_C5.0-260924-2115-image-boot.7z` (31,987,877 B), `…-image-firmware.7z` (118,916,566 B), `…-hash.sha256` | `refs/` (boot images verified against the SHA-256 list) |
| Nothing OS 5.0 full OTA | `https://android.googleapis.com/packages/ota-api/package/a557ce052fc25faeb74aa2c44235ba3b4901222f.zip` (7,705,325,772 B, SHA-256 `1db1ae7925fb134ff47e897846bd48b39651f62f2e066130fa2bbd3936f9724b`; archive.org mirror) | zip deleted after extraction (never committed); extracted `vendor_x`/`odm_x` kept at `refs/ota-out/` |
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
- The Mac's home directory is mounted inside the VM at `~/`, so `~/ios-nothing`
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

### `make check` on ARM64 Linux (2026-12-16: exit 0)

`make check` in `~/work/ios-hyper` (lint, boards-check, kconfig-check, docs-check and all host +
aarch64 driver tests) passes: **exit 0**, no `FAILED` lines, mutate.sh 5 checks ok. The first run
(6m55s, before aarch64 tools were installed) failed on three items; two full reruns found one more
host-compiler issue. Causes and fixes (in the fork, commits `ed020c1`, `1f72a1c`):

| Item | What happened | Cause and fix |
| --- | --- | --- |
| `touch_fts_thread_test` → `bring_up_fails` | Expected `touchscreen unavailable` but the 10 s wait expired inside the bit-bang fallback probe | Host `fakekernel.c` used `nanosleep` for every wait; on OrbStack a 1 µs nanosleep takes ~1.3 ms (~3 ms under sanitizers), so the 1 µs bit-bang sleeps made the probe take >10 s. `workbench/fakekernel/fakekernel.c`: waits of ≤200 µs now spin; longer ones still sleep. `bring_up_fails` passes (~3 s). |
| `rpmh_test` → `no_answer` | Took 5988 ms (and 6086 / 5281 ms in reruns), test wants 150 ms … 5 s | Same timer-slack cause: RPMh's 2000 × `sleep_us(100)` retry loop rounded 100 µs sleeps to 1–3 ms → ~6 s. With ≤200 µs spinning, `no_answer` passes (~0.6 s incl. process start). |
| `minicrypto_test` (host) | GCC 15 compile error: `__builtin_arm_rsr64` implicit declaration | Host `cc` on Ubuntu ARM64 is GCC, which has no ARM `__builtin_arm_rsr64`; `workbench/run.sh` now probes the compiler and adds `-DCC_DIT_MAYBE_SUPPORTED=0` when missing. Host and aarch64 tests both pass (193 checks each). |
| `mutate.sh` (example_led) | First log stopped at its header with exit 2 | All 5 checks pass by hand (`caught by: pin_in_use`, `MISSED` expected, compile errors expected, `does not include board/ddr.c`); the old log's truncation was `make` ending after earlier failures. Now prints `mutate.sh: 5 checks, ok`. |
| aarch64 half of driver tests | Skipped first run (`no aarch64-linux-gnu-gcc or qemu-aarch64`) | `gcc-aarch64-linux-gnu` and `qemu-user` installed; both host (sanitizers) and aarch64 (qemu-aarch64) runs execute and pass. |

The fork's `kernel/build.sh` was also recorded non-executable (`100644`) and is fixed (`ed020c1`).

### Mu-Silicium build environment (added 2026-12-16)

- Mu-Silicium fetched at ios-hyper's pin (`7a2ada1…`) with submodules and ios-hyper's patches:
  **5.7 GB** in `~/work/ios-hyper/build/Mu-Silicium`; `.venv` with its pip requirements.
- Added `mono-devel` (Ubuntu 26.04 arm64) — `stuart_update` runs NuGet through mono.
- Moved `Mu_Basecore/BaseTools/Bin/nasm_ext_dep.yaml` aside: `mu_nasm` NuGet is not available for
  ARM64 and NASM is unused by the AArch64 CLANGPDB build (ARM64 build quirks for upstream).
- Reference build `onyx`: update + build **Success** (49 images verified, 14 s).
- `metroidPkg` build: update + build **Success** (49 images verified, 14 s) → `SILICIUM_UEFI.fd`
  3,145,728 B, `Mu-metroid.img` 2,027,520 B in `refs/uefi-metroid-out/` (see docs/uefi.md).
- Later same day: rebuilt with `SmBiosTableDxe` removed and the ported driver workarounds
  (`uefi/patches/`) → `Mu-metroid-patched.img` 2,023,424 B, SHA-256 `e2b455d0…f05c06`; private
  diag images and map/boot-image checks recorded in docs/uefi.md.
- Sources committed in this repo under `uefi/metroidPkg/` + `uefi/metroid.toml`; build steps in
  `uefi/README.md`.

### Loader, kernel and QEMU on ARM64 Linux (2026-12-16)

Added for the HakiOS side: `gawk autoconf automake uuid-dev` (host tools; `uuid/uuid.h` was missing
for XNU's `exporthdrs`) and `qemu-system-arm qemu-efi-aarch64` (QEMU `virt` with AAVMF).

- **Kernel**: `JOBS=8 make kernel` in `~/work/ios-hyper` assembled `../xnu-12377-hakios` (601 MB,
  Apple XNU 12377.121.6 + HakiOS overlay/patches) and `../xnu-12377-hakios-deps` (151 MB, fetched
  by `kernel/deps/stage1.sh`), then linked with theos cctools:
  `BUILD/obj/mach.development.bcm2837` 20,128,504 B, SHA-256
  `7c95519acada81d9f1d049bab358a5bd3d120b23d3eec9a1a45cce163c2f9cd2`; board table 3 boards
  (metroid, popsicle, qemu-virt), kconfig 62/62 symbols on.
  - Before the build: `kernel/build.sh` was recorded `100644` in the fork → `chmod +x`.
  - `drivers/board/sm8850_dsp.c` includes three audio-graph headers made from a phone's ACDB and
    never committed; the build used the same stand-ins as `kernel/syntax-check.sh`, written
    untracked to `$XNU_SRC/bsd/dev/board/sm8850_adsp_{graph,graph_rec,voice}.h`.
- **Loader**: `make loader` built `loader.efi` with a placeholder identity (no
  `../ios27/DeviceTree.bin` on the VM). Fork commit `17a234f` lets the loader tell two boards
  apart at the same framebuffer base by `fb-width`/`fb-height` (metroid 1260×2800; popsicle has
  no size = wildcard) and lets `mkboot.py` write Android boot header v4. `board.dts` now has
  `loader { fb-base = <0xFC800000>; fb-width = <1260>; fb-height = <2800>; }` and
  `uefi { fd-base = <0xA7100000>; fd-size = <0x300000>; header-version = <4>; }`; with both
  metroid and popsicle packages present `tools/boards.py check` passes (3 boards, 3 SoCs).
  Loader rebuilt for the phone with `LOADER_CFLAGS="-DPAYLOAD_BASE=0xE4000000ULL"
  LOADER_BASE=0xE8000000`: 463,360 B, embeds `metroid`, PE ImageBase `0xE8000000`.
- **HakiOS boot image (offline wiring, 2026-12-16)**:
  - `MemoryMapLib` reserves `XNU Payload` at `0xE4000000` size `0x04000000`;
    `uefi/patches/metroid-xnuloader.patch` sets `XnuLoader.h` payload base to `0xE4000000`
    (metroid build applied it after ios-hyper's Mu-Silicium patch; `BdsDxe.efi` contains the
    `0xE4000000` literal and none for popsicle's `0xE0600000`). All final FD builds include both
    changes and were rebuilt (patched FD `160bd9f1…c3ec`, core/diag FD `4a805b2d…64cdb`).
  - BootShim rebuilt with `-DPAYLOAD_BASE=0xE4000000` (176 B): disassembly shows the FD copy loop
    to `0xA7100000` (`0x300000`) then the `XNUP` copy loop to `0xE4000000`.
  - Private UEFI dir for `tools/image.py build`: `SILICIUM_UEFI.fd` (patched FD, XNU Payload
    reserved) + `BootShim.bin` (payload variant) + `device-tree.dtb` (`fdt-live.dtb`).
    `python3 tools/image.py build --board metroid --uefi DIR --out OUT` produced
    `build/images/metroid/{boot.img,metroid.payload,manifest.json,README.md}`; manifest
    `code.changed: false` at fork `17a234f`, kernel `7c95519a…c2f9cd2`, loader
    `3eaa7678…98aa26`, defconfig `phone_first` cmdline.
  - `hakios/boot.img` 9,146,368 B SHA-256 `6f8805…6802a7`; `hakios/metroid.payload` 20,592,120 B
    SHA-256 `3233a9…1947606`. Verified: header v4 (`ks=9,132,331`, ramdisk `dummy`, header size
    1584, sig size 4096), gzip kernel = BootShim (176) + FD (3,145,728) + payload (20,592,120) +
    8 zero pad; appended DTB = live FDT (738,235 B); payload `XNUP` entries `loader.efi` (463,360),
    `kernel` (20,128,504), `cmdline` (144 B). Fork commit `6922690` adds header v4 to
    `tools/image.py`'s reader and `tools/image.py verify` reports
    `metroid, 17a234f, phone_first: as its manifest says`. Private build inputs are in
    `refs/uefi-metroid-out/hakios-uefi-inputs/`.
- **QEMU**: `make qemu` exited 0: `qemu_boot_test.sh` (loader + kernel + shell tests, no panic),
  `qemu_post_test.sh` (34 of the kernel's tests, 1477 checks passed, 0 failed) and
  `qemu_smp_test.sh` (4 processors and 1 processor, no panic) all passed.
- HakiOS payload regions `PAYLOAD_BASE = 0xE4000000` (64 MB) and loader base `0xE8000000` were
  checked free against the live DT reserved-memory, ABL `Final RAM Partitions` and
  `MemoryMapLib`, and wired into `hakios/boot.img` (see the HakiOS boot image bullet above).

### Toolchain — complete inside the VM

| Tool | State |
| --- | --- |
| clang / lld / llvm | 21.1.8 (Ubuntu 26.04) |
| Go | 1.26.8 |
| dtc | 1.7.2 |
| theos | `~/theos`, `toolchain/linux/iphone` + `sdks/iPhoneOS16.5.sdk` |
| `qemu-user`, `gcc-aarch64-linux-gnu` | installed (`qemu-aarch64`, `aarch64-linux-gnu-gcc`) — ready for the aarch64 test runs |
| Rust | `rustc 1.99.1 (58cf8f9c3 2026-10-13)`; targets `aarch64-apple-ios`, `aarch64-unknown-linux-gnu` |
| `ipsw` | 3.1.762 (`~/bin/ipsw`, build 92be5e7) |
| `erofs-utils` (`fsck.erofs`) | installed — used to extract the OTA's EROFS `vendor`/`odm` images |
| iOS 27.0 (24A437) IPSW | **downloaded and verified**: 10,706,997,265 bytes, SHA-256 `e6975490354ada847d76141b15b6e397828f737266f47cc04f7da57fe3ee904f` (matches ipsw.me), at `refs/iPhone12,1_27.0_24A437_Restore.ipsw` on the Mac (never committed) |
| Full OTA zip | **downloaded, verified, extracted, then deleted**: 7,705,325,772 bytes, SHA-256 `1db1ae7925fb134ff47e897846bd48b39651f62f2e066130fa2bbd3936f9724b`; `vendor` (4,488,921,088 B) + `odm` (1,134,592 B) extracted with `payload_dumper`, opened with `fsck.erofs` into `refs/ota-out/{vendor_x,odm_x}` (5.0 GB + 2.1 MB) for inspection |

Vendor findings from the EROFS extraction are in [hardware.md](hardware.md): cameras (OV50H wide,
S5KJN1 front + ultra-wide, S5KJN5 tele, from `lib64/camera/*arbok*`), sensors (ICM-4x6xx IMU,
MMC56x3x magnetometer, TMD3765 ALS/prox from `pakala_qrd_*`), WCN7750/kiwi WLAN configs, GPU
firmware `gen80000_*`, ACDB `tuna_qrd/QRD_tuna_acdb_cal.acdb`, model A024, board `sun`.

### Phone UEFI unpacked offline

`python3 tools/ios-hyper/phone/uefi-extract.py refs/fw-out/uefi.img refs/uefi-extracted` works on the
stock `uefi.img`: 175 files (12 MB) → `refs/uefi-extracted/{QcomPkg,ArmPkg,EmbeddedPkg,FatPkg,MdeModulePkg,RawFiles}`
(never committed). Details in [uefi.md](uefi.md).

## Phone runtime pull (2026-12-16, temp root + adb + fastboot)

With KernelSU temp root (`adb shell` already uid 0 via `/system/bin/su`) on build
`C5.0-261127-1550`, pulled into `refs/phone-live/` (private, never committed): `nt_uefi.img`
(64 MiB), `nt_kmsg.img` (64 MiB), `uefivarstore.img` (512 KiB), `props.txt`, `cmdline.txt`,
`iomem.txt`, `dmesg.txt`, `latest-boot-kmsg.txt`, `runtime-sysfs.txt`,
`fastboot-getvar.txt`. Findings are recorded in [hardware.md](hardware.md) and
[uefi.md](uefi.md):

- `gsi_tool` present (`/system/bin/gsi_tool`, `status` → `normal`), `com.android.dynsystem`
  installed → DSU path is available for the persistent install later.
- `fastboot getvar`: `product: sun` (not `metroid`), `unlocked: no`, `current-slot: a`,
  `slot-count: 2`, `secure: yes`, `variant: SM8 UFS`, `is-userspace: no`, `partition-type:uefi: raw`,
  `partition-size:uefi: 0x500000`, `max-download-size: 805306368`.
- Current `nt_uefi` latest `Final RAM Partitions` is identical to the Dec 5 backup list; `Sec.efi`
  at `0xA7001000`, `DxeCore.efi` around `0xD73CD000`. Current boot kernel log sees
  `splash_region 0xfc800000..0xff2fffff` (44,032 KiB) and drives the panel 1260×2800 at 120/90 fps.
- Runtime confirms: PMIC arbiter v7 `0x70020000`; `rtc@6100` on PMK8550; PMIH010x `hv-haptics@f000`;
  FocalTech FTS v4.2 on SPI `a90000` (`input fts_ts`, firmware
  `/vendor/firmware/focaltech_ts_fw_boe.bin` 147,456 B, Linux gpio 688/701 = TLMM 176/189);
  two TFA986x amps (`5-0034`, `5-0035`), WCD939x I2C `3-000e`; `aw9380x_cap` `8-0012` (13 input
  nodes) beside `haptic_hv` `15-005a` and PMIH010x haptics; Adreno825 (`gpu_model`, 264–1150 MHz
  table); UFS SKhynix HN8T174EJKX075 A304 with ICE v4.0.3 / MCQ 9 queues; WCN7750/icnss2; all four
  cameras probe (`ov50h_main`, `s5kjn1_uw`, `s5kjn5_tele`, `s5kjn1_front`).
- Latest boot cmdline: `haptic.uefi_f0=1714 haptic.uefi_f0_calidata=3` (first pull was 1711).
- `adb reboot bootloader` + `fastboot reboot` returned to Nothing OS; temp root was lost after the
  reboot (re-root needed for further root pulls).

## Phone pull (2026-12-16, temp root + adb, read-only)

Ran `./scripts/pull-phone.sh ../refs/phone-pull` on the owner's Nothing Phone (3) (without
`--partitions`): `fdt-live.dtb` (738,235 B, SHA-256 `8589fa71…34a99d`), `cmdline-live.txt`,
`props.txt`, `SHA256SUMS`, all in `refs/phone-pull/` (never committed). Decompiled to
`phone-live.dts` (35,802 lines) and compared with `tools/boards.py compare metroid --dts phone-live.dts`:
same result as the offline merged tree (35 values as in the tree, 1 intentional TLMM difference, 12 not
in any tree). Findings and confirmed values: [hardware.md](hardware.md), "Live phone pull".

Note: the phone runs **`C5.0-261127-1550`** (slot `_a`, SKU `ROW`, vendor build level Android 15), newer
than the `Metroid_C5.0-260924-2115` OTA/extracted images used for the offline analysis. The bootloader
reported `ro.boot.verifiedbootstate=green` and `ro.boot.flash.locked=1` at pull time.

## Partition backup (2026-12-05) analysed

The owner's full partition dump (`~/Downloads/partitions_backup`, 114 files, 5.1 GB)
was hashed, decompiled and its bootloader log read (all kept outside the repo; copies of the small
UEFI/boot-chain partitions in `refs/phone-backup/`, 177 MB):

- slot **b** images = build `260924` (match the Nothing Archive OTA images; `uefi_b` prefix = OTA
  `uefi.img`), slot **a** = older build (dtbo 127 overlays, overlay at index 123; `uefi_a` differs in
  91/175 driver files). Current phone runs slot `_a` on `261127` (`dtbo_idx=145`), so the backup is
  stale for slot a — pull current `uefi_a` etc. with `--partitions`.
- `uefi_b.img` ELF: single PT_LOAD paddr **`0xA7000000`**, size `0x2A8000`, FV at `0x1000`.
- `nt_uefi.img` (Nothing `NOTING_RKL_V0` bootloader log, 128 boots): `Sec.efi` loaded at `0xA7001000`
  every boot; UEFI `6.0.260924.BOOT.MXF.2.5.1-00294-PAKALA-1`; RAM installed 12288 MB / available
  11982 MB; chip `SM8735` 1.1; UFS SKhynix `HN8T174EJKX075`; haptic detected as **Awinic AW86938**
  (`f0=1711`, cal data `0x03`); UEFI "Final RAM Partitions" memory map (incl. `0xA7000000`
  len `0x11000000`). **The log contains the phone's serial/ECID/JTAG ID: private, never commit.**
- Details: [uefi.md](uefi.md) and [hardware.md](hardware.md).

### Current build dump (2026-12-16, `~/Desktop/dump` → `refs/phone-current/`)

Fresh slot a dump from the running build (`C5.0-261127-1550`), nine files now: `boot_a.img` (kernel
`6.6.127-android15-8-g48ecd0dc7be8-ab16146939-4k`), `dtbo_a.img` (149 overlays, Nothing overlay at
index 145), `vendor_boot_a.img` (v4, 19 FDTs, ramdisk 9,081,813 B), `uefi_a.img` (rebuilt Nov 27
2026, ELF `PT_LOAD` still at `0xA7000000` size `0x2A8000`; 175 drivers extracted to
`refs/uefi-current-extracted/` — 91/175 files differ from the 260924 set), `init_boot_a.img`,
`vbmeta_a.img`, `xbl_a.img`, `abl_a.img`, `bluetooth_a.img` (FAT16; `ornbtfw10.{mbn,tlv,ver}` +
`ornnv10.bin` extracted to `refs/phone-current/bluetooth/`). SHA-256 values in
[hardware.md](hardware.md).

## Firmware audit (2026-12-16)

Every value in `docs/hardware.md`, `docs/uefi.md`, `board.dts` and `soc.dtsi` was re-checked against
the live FDT, `vendor`/`odm` image, current slot-a dump and the Dec 5 backup. Corrections made:
display is 120 Hz (live DT timings 120/90/60 Hz; the recovery `TW_FRAMERATE=144` was not the panel
rate); flash/torch is PMXR2230 `qcom,flash_led@ee00` (`qcom,qti-pm8350c-flash-led`); audio active path
is WCD939x + 2× TFA98xx on `i2c@a94000` (WSA884x / `wsa-macro` / WCD9378 are disabled in DT); SPMI
PMIC enabled vs disabled nodes listed; only 62 `Panel_*.xml` in the UEFI raw files; display size is
70 × 154 mm active area from DT (no 6.67" figure in the dump); UEFI hashes shortened consistently.

## Reproducibility notes

- All boot/firmware images extracted so far matched the SHA-256 values in
  `Metroid_C5.0-260924-2115-hash.sha256` published with the Nothing Archive release.
- The full OTA's SHA-256 is recorded here once its download completes.
- `docs/hardware.md` records every hardware fact and which file it came from.
