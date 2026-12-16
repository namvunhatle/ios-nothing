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
  (`uefi/patches/`) → `Mu-metroid-patched.img` 2,023,424 B, SHA-256 `6f61132e…59a19`; private
  diag images and map/boot-image checks recorded in docs/uefi.md.
- Sources committed in this repo under `uefi/metroidPkg/` + `uefi/metroid.toml`; build steps in
  `uefi/README.md`.

### Loader build check on ARM64 Linux

With the `metroid` package copied into `arch/arm64/boot/dts/metroid/`, `arch/arm64/boot/build.sh` in
the VM produces `loader.efi` (462,848 bytes) with clang/lld. `build/boards/platforms.h` still lists
only `popsicle` and `qemu-virt`: that table is filled from boards that have a `loader { }` section,
and `metroid` has none yet (framebuffer base etc. are unknown until the UEFI/loader runs on the phone
or the live device tree is read). The build itself is clean on ARM64.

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
