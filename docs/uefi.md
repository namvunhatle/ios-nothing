# UEFI notes — Mu-Silicium on SM8735 / `metroid`

The HakiOS loader is a UEFI application: nothing starts on the phone before a UEFI runs from
`fastboot boot`. This is the first real gate after the phone data is in hand.

## What exists today

| Package | Device | SoC | Where |
| --- | --- | --- | --- |
| `popsiclePkg` | Xiaomi 17 Pro Max | SM8850 | ios-hyper `uefi/popsiclePkg` (+ patches in `uefi/patches/`) |
| `pongPkg` | Nothing Phone (2) | SM8475 | `Project-Silicium/Mu-Silicium` `Platforms/Nothing/pongPkg` |
| `spacewarPkg` | Nothing Phone (1) | SM7325 | `Project-Silicium/Mu-Silicium` `Platforms/Nothing/spacewarPkg` |

There is **no** platform package for SM8735 / `tuna` / `sun` (or for `metroid`) in Mu-Silicium or in
any public repository found so far (searched 2026-12-16). One has to be built.

## What the phone's own UEFI and bootloader log give us (2026-12-16)

Sources (all private, kept outside the repository in `refs/`):

- **Current build `C5.0-261127-1550` slot `_a` dump (2026-12-16)** — `~/Desktop/dump`,
  copied to `refs/phone-current/` (247 MB):
  - `uefi_a.img` (5,242,880 B, SHA-256 `9508a5c9c7301722…`): ELF64, one `PT_LOAD` at **`0xA7000000`**,
    filesz/memsz `0x2A8000`, FV at `+0x1000`; build stamp **Nov 27 2026**,
    `QC_IMAGE_VERSION_STRING=BOOT.MXF.2.5.1-00294-PAKALA-1`, source tree `…/BonitoLAA/…/RELEASE_CLANG160LINUX/…`.
    `uefi-extract.py` → 175 files in `refs/uefi-current-extracted/` (same names as 260924; 91/175
    files differ from the 260924 set — rebuilt).
  - `dtbo_a.img` (52,428,800 B, SHA-256 `4c4bf125abf86e9f…`): **149 overlays**, the Nothing overlay
    (matrix_leds + focaltech) at index **145** (312,309 B) — matches live `ro.boot.dtbo_idx=145`.
  - `vendor_boot_a.img` (100,663,296 B, SHA-256 `2378781d72564fb7…`): vendor_boot v4, ramdisk
    9,081,813 B, DTB section 8,293,259 B = 19 FDTs (Tuna base + Sun/SunP/…).
  - `boot_a.img` (100,663,296 B, SHA-256 `0bf5a77011a17d37…`): header v4; kernel
    `6.6.127-android15-8-g48ecd0dc7be8-ab16146939-4k`.
  - `init_boot_a.img` (8,388,608 B, `933aae9bf7831c6e…`), `vbmeta_a.img` (65,536 B,
    `71b35a7a72b24021…`, AVB0 flags 0), `xbl_a.img` (6,291,456 B, `079bd4aed24f2e87…`, ELF32
    RISC-V, `BOOT.MXF.2.5.1-00294-PAKALA-1.118837.3`), `abl_a.img` (8,388,608 B,
    `d709823baf3b005f…`, ELF32 ARM).
  - `bluetooth_a.img` (8,388,608 B, `84f9daab36f9539b…`): FAT16 volume with `image/ornbtfw10.mbn`
    (135,951 B), `image/ornbtfw10.tlv` (123,975 B), `image/ornbtfw10.ver`
    (`BTFW.ORNE.1.0.0-00178-PATCHZ-1.121929.3.177727.3_DEF`) and `image/ornnv10.bin` (9,904 B NVM),
    extracted to `refs/phone-current/bluetooth/` — the WCN7750 Bluetooth patch/NVM for later.
- `refs/phone-backup/uefi_b.img` — slot b's `uefi` partition (260924 build, 5,242,880 B); its first
  2,797,568 bytes are byte-identical to the OTA `uefi.img` (SHA-256 `77de75d4…`), giving the same 175
  files as `refs/uefi-extracted/` (the 260924 set).
- `refs/phone-backup/uefi_a.img` — an older slot a build (kernel `…-ab15218529-4k`, dtbo_a 127
  overlays with the Nothing overlay at index **123**), 91/175 driver files different from 260924.
- `refs/phone-backup/nt_uefi.img` — 64 MB Nothing partition `NOTING_RKL_V0` holding the rotating
  bootloader logs (128 boots: PBL/SBL, XBL, UEFI DXE, ABL/BDS). **Contains device identifiers
  (serial, ECID, JTAG ID): never commit or share it**; only the non-identifying facts below are in
  this document. The logs were written by the 260924 UEFI (`6.0.260924…`, Sep 24 2026 build); the
  current `uefi_a` is the Nov 27 rebuild of the same 00294 line and keeps the same FD layout.
- `~/Downloads/partitions_backup` — the full 5.1 GB partition backup taken 2026-12-05
  (114 files). Slot mapping found by hashing:

  | Slot in backup | Build | Evidence |
  | --- | --- | --- |
  | `_b` (boot_b, dtbo_b, vendor_boot_b, uefi_b) | **C5.0-260924-2115** | boot_b SHA-256 = OTA boot.img (`65f8995d…`), dtbo_b = OTA dtbo.img (149 overlays), vendor_boot_b = OTA vendor_boot.img (`46f2ad4a…`), uefi_b prefix = OTA uefi.img (`77de75d4…`) |
  | `_a` (old slot before the 261127 update) | older build (kernel `6.6.127-android15-8-g1a9b880d342b-ab15218529-4k`) | dtbo_a has 127 overlays (Nothing overlay with matrix_leds + focaltech at index **123**), uefi_a differs (91/175 files) |

  Slot a was overwritten by `261127` after Dec 5; the current slot a images are the Desktop/dump
  set above (nine files: boot_a, dtbo_a, init_boot_a, uefi_a, vbmeta_a, vendor_boot_a, xbl_a, abl_a,
  bluetooth_a — all different from the backup/OTA).

### Settled from the ELF and the bootloader log

| Item | Value | Source |
| --- | --- | --- |
| **UEFI FD base** | **`0xA7000000`** | `uefi_b.img` (260924) and the current `uefi_a.img` (261127) ELF64 each have one `PT_LOAD`: paddr/vaddr `0xA7000000`, file offset `0x1000`, filesz = memsz `0x2A8000`; FV starts at +`0x1000`; bootloader log shows `Sec.efi` loaded at `0x0A7001000` on every logged boot |
| Stock FD image size | `0x2A8000` (2,785,280 B) | FV length in the ELF; partition is 5,242,880 B |
| `Sec.efi` / `DxeCore.efi` load addresses | `0xA7001000` / `~0xD73CB000`–`0xD73C4000` (varies per boot) | log lines ` - 0x0A7001000 [ 1236] Sec.efi`, ` - 0x0D73CB000 [ 1346] DxeCore.efi` |
| UEFI version | log: `6.0.260924.BOOT.MXF.2.5.1-00294-PAKALA-1`, built `Sep 24 2026 21:54:43`; current `uefi_a.img`: same `BOOT.MXF.2.5.1-00294-PAKALA-1`, rebuilt **Nov 27 2026** (261127) | log; strings in `refs/phone-current/uefi_a.img` |
| Platform / chip | `QRD` subtype `0`, `SM8735` ver `1.1`, SKU ID `2`, P_Code `1`; PBL variant `SocBonitoLAA` | log |
| RAM (this phone) | **Installed 12288 MB** (`0x300000000`), available 11982 MB (`0x2ECE3E000`), memory base `0x80000000`; DDR up to 4224 MHz, current 2096 MHz | log (the phone is the 12 GB variant) |
| Storage | UFS, SKhynix `HN8T174EJKX075`, firmware `A304` | log |
| Haptic part | **Awinic AW86938** (`I2CHapticDxe: detected aw86938`, driver v1.5.0); `f0=1711` Hz, `f0_pre=1700`, cal limits 1445–1955, cal data `0x03`; SMEM params `0x6AF 0x6CC 0x3 0x153 0x115 0xE1`; exposed on the cmdline as `haptic.uefi_f0=1711 haptic.uefi_f0_calidata=3` | log + live cmdline |
| xbl / abl | `xbl_a.img` (6,291,456 B) is an ELF32 **RISC-V** binary; `abl_a.img` (8,388,608 B) an ELF32 ARM binary | `file`; Dec 5 backup slot a: xbl_config_a `0x578312ff…`, devcfg_a `0xe358ad06…` |
| Other partitions in the backup | `toolsfv.img` (1 MB, a small FV), `uefivarstore.img` (512 KB, `PTBL` variable store), `spunvm.img`, `vm-bootsys_*`, `nt_kmsg.img`, `nt_log.img`, `nt_reserve1/2.img`, `rawdump.img`, `modem_a/b` (367 MB each), `dsp_a/b` (67 MB), `bluetooth_a/b` (8 MB), full A/B firmware set | directory listing |

### UEFI memory map printed by the bootloader ("Final RAM Partitions")

From the log (base : available length, hex; a repeated boot shows the same list):

```
0x81300000 : 0x100000     0x81960000 : 0xA0000      0x81A40000 : 0x1C0000
0x81CF5000 : 0xB000       0x81F00000 : 0x300000     0x82460000 : 0x40000
0x82800000 : 0x2200000    0x94E9C000 : 0x64000      0x96F80000 : 0x80000
0x9F880000 : 0x6B80000    0xA7000000 : 0x11000000   0xB81C0000 : 0x1FE40000
0xD8600000 : 0x0          0xE2320000 : 0x1D4E0000   0xFFE00000 : 0x200000
(+ four large high-address entries printed in the raw log)
```

The `0xA7000000` region is 272 MB available and is where the bootloader places the UEFI FD
(`Sec.efi` at +0x1000). The full raw map is in `refs/phone-backup/nt_uefi.img` (don't commit it).

### Candidate board values (to hold against the running loader)

```dts
uefi {
	fd-base = <0xA7000000>;   // confirmed by the stock ELF paddr and Sec.efi load address
	fd-size = <0x300000>;     // stock FD is 0x2A8000; Mu-Silicium build pads to 0x300000 like popsicle
	header-version = <4>;
};
loader {
	fb-base = <0xFC800000>;   // candidate: splash_region@fc800000 (0x2b00000) in the DT; verify from the loader log
};
```

The `splash_memory` region in the device tree (`0xfc800000` size `0x02b00000`) is the same address
popsicle's loader reports as its framebuffer base, so it is the first candidate for `fb-base`.

## Stock UEFI drivers in hand

- Extracted from the stock `uefi.img` / `uefi_a/b` partitions with ios-hyper's
  `tools/ios-hyper/phone/uefi-extract.py` (opens the ELF's LZMA-compressed inner firmware volume):
  **175 files** per set — current build `261127` in `refs/uefi-current-extracted/` (authoritative for
  the port), 260924 in `refs/uefi-extracted/`, old slot a in `refs/uefi-backup-extracted/` (all three
  have the same file names; 91/175 files differ between versions).

  | Group | Modules seen |
  | --- | --- |
  | Storage / bus | `UFSDxe`, `SdccDxe`, `SPIDxe`, `I2CDxe`, `QupDxe`, `GpiDxe`, `TLMMDxe`, `HSUartDxe`, `SerialPortDxe` |
  | Display / UI | `DisplayDxe`, `FontDxe`, `ButtonsDxe`, `SimpleTextInOutSerialDxe`, `I2CHapticDxe` |
  | Power / clocks | `PmicDxe` (`PmicDxeLa`), `PmicGlinkDxe`, `ClockDxe`, `RpmhDxe`, `RscDxe`, `CmdDbDxe`, `PwrUtilsDxe`, `NpaDxe`, `VcsDxe`, `SPMIDxe`, `TsensDxe`, `CPRDxe`, `DDRInfoDxe`, `QcomChargerDxe` (`QcomChargerDxeLA`), `ChargerExDxe`, `UsbPwrCtrlDxe` |
  | USB | `UsbInitDxe`, `UsbfnDwc3Dxe`, `UsbConfigDxe`, `UsbDeviceDxe`, `UsbBusDxe`, `UsbKbDxe`, `UsbMassStorageDxe`, `XhciDxe`, `XhciPciEmulationDxe` |
  | Trust / boot | `TzDxe` (`TzDxeLA`), `ScmDxeCompat`, `VerifiedBootDxe`, `ShmBridgeDxe`, `FeatureEnablerDxe`, `PILDxe`, `PILProxyDxe`, `QcomBds`, `BootloaderLoggingDxe`, `NT_DeviceInfoDxe` (Nothing's own), `QcomChargerApp`, `Ebl` |
  | Raw files | `BDS_Menu.cfg` (Qualcomm stock menu), 62 `Panel_*.xml` + `PanelSimConfig.csv` including **`Panel_rm692j0_120hz_fhd_plus_dsc_cmd.xml`**, `SecParti.cfg`, `uefiplat.cfg`/`uefipil.cfg` (deprecation notes only, configuration moved to device tree), `logo1.bmp` (68 raw files in all, per set) |

- **Panel configuration from the phone's own UEFI**: `Panel_rm692j0_120hz_fhd_plus_dsc_cmd.xml` —
  "RM692J0 Boe Single DSI DSC Command Mode Amoled Panel (1260x2800 24bpp)", horizontal porch
  32/16/16, vertical 40/40/4, 4 DSI lanes, DSC 1.1, slice 630×70 ×2 per packet, TE pin used.
- **Device configuration** (`uefiplat.cfg`/`uefipil.cfg`) is now only a pointer to device-tree UEFI
  configuration; the phone's UEFI settings live in its DT/FV.
- **Merged device tree**, live FDT (`phone-live.dts`) and `soc.dtsi` blocks (GIC, UFS, SPMI, RPMH,
  TLMM, GIC redistributor details).

## Build status (2026-12-16): `metroidPkg` builds on ARM64

The package sources live in this repository under `uefi/metroidPkg/` (+ `uefi/metroid.toml`); the
build recipe and Linux-ARM64 quirks are in [uefi/README.md](../uefi/README.md). Built in the OrbStack
Ubuntu 26.04 arm64 VM against Mu-Silicium at ios-hyper's pin (`7a2ada1…`, with its patches):

- Upstream `onyx` (POCO F7, same SM8735/Bonito) first: **build Success**, `Mu-onyx.img` 1,740,800 B
  — toolchain (clang/lld 21, `CLANGPDB_AARCH64_PREFIX=aarch64-linux-gnu-`) validated.
- **`metroid`**: `--update` + build **Success**, 49 images verified, build time ~14 s:
  - `Build/metroidPkg/DEBUG_CLANGPDB/FV/SILICIUM_UEFI.fd` — 3,145,728 B (`0x300000`), SHA-256
    `15e2289ebe2de456e632356f9d8097d8cf515bc78c56fb572428e7cb8e370e17`
  - `SILICIUM_UEFI.fd-bootshim` 3,145,840 B (`a939597d…92b1`), `.gz` 1,273,757 B (`409ed5b9…87bb`)
  - `Mu-metroid.img` 2,027,520 B (`ANDROID!`, header v4, kernel = BootShim + gzipped FD), SHA-256
    `b85f6aa2a9dfbebdefd8ac680488b3b2e24164b910df6ade0753afd91dca11c1`
  - Artifacts copied outside the repo to `refs/uefi-metroid-out/` (never committed).
- Quirks fixed for ARM64: installed `mono-devel` (NuGet in `stuart_update` needs mono) and moved
  `Mu_Basecore/BaseTools/Bin/nasm_ext_dep.yaml` aside because the `mu_nasm` NuGet has no ARM64
  binary and NASM is not used by the AArch64 CLANGPDB build.
- Package choices: upstream onyx memory layout (`FD_BASE 0xA7100000`, `FD_SIZE 0x300000`, stack
  `0xA760D000`), `PIL_Reserved` extended to `0x88100000..0x9F880000` for metroid's reserved
  subsystem memory, FB 1260×2800, SMBIOS Nothing/metroid/A024, DT blob = `phone-live.dtb`,
  `Binaries/metroid` = the 175 current-build (261127) drivers; 7 onyx-only drivers removed.
- **Not yet run on the phone** (bootloader was locked at pull time). Next: unlock → `fastboot boot
  Mu-metroid.img` → screen photo + `nt_uefi` log.
- **Runtime re-pull (2026-12-16, temp root + fastboot)**: pulled the current `nt_uefi`, `nt_kmsg`,
  `uefivarstore` and sysfs/dmesg into `refs/phone-live/` (private). The latest `Final RAM Partitions`
  is identical to the Dec 5 list above; `Sec.efi` loads at `0xA7001000`, `DxeCore.efi` around
  `0xD73CD000`; UEFI version string still reports `6.0.260924.BOOT.MXF.2.5.1-00294-PAKALA-1`;
  boot kernel log shows `haptic.uefi_f0=1714 haptic.uefi_f0_calidata=3` (was 1711 at first pull),
  `splash_region` at `0xfc800000..0xff2fffff`, PMIC arbiter v7 `0x70020000`, FocalTech FTS v4.2,
  TFA986x ×2, Adreno825 (`gpu_model`), UFS ICE v4.0.3, WCN7750/icnss2 and all four camera probes.
  `gsi_tool` is present (`status normal`, `com.android.dynsystem` installed). `fastboot getvar`
  gives `product: sun`, `unlocked: no`, `secure: yes`, `current-slot: a`, `variant: SM8 UFS`,
  `partition-size:uefi 0x500000`. Temp root was KernelSU (`/system/bin/su`, uid 0) and is lost
  after the fastboot reboot until re-rooted.

## Offline verification (2026-12-16)

Done later the same day, still without booting the phone.

### Map, boot image and firmware content

- **Memory map vs live DT and ABL**: none of the UEFI `AddMem` regions of `MemoryMapLib` overlap
  each other; no usable (BsData/RtData/Conv) region overlaps any `reserved-memory` node of the live
  FDT. The 20 DT reserved nodes outside the map (`gunyah_hyp_mem`, `tz_merged_mem`, `oem_vm_mem`,
  `llcc_lpi_mem`, …) lie outside every mapped region. `Display_Reserved` (`0xFC800000`, `0x2B00000`)
  equals the DT's `splash_region`; the 1260×2800×32 bpp framebuffer is 14.1 MB inside it. Every
  usable region lies inside an ABL `Final RAM Partitions` available range; the `AddMem` regions not
  inside those ranges are all deliberate `Reserv` entries (`XBL_DT`, `AOP`, `UEFI_Log`, `SMEM`,
  `PvmFw`, `PIL_Reserved`, `XBL_Ramdump`).
- **`Mu-metroid.img`** (first build): header v4; the gzip kernel decompresses byte-for-byte to
  `BootShim.bin` + `SILICIUM_UEFI.fd`; the bytes after the gzip stream are exactly `fdt-live.dtb`
  (`d00dfeed`, 738,235 B). BootShim disassembly copies `0x300000` bytes to `0xA7100000`; the FD
  starts with `b +0x1000` into SEC. FD size is `0x300000`, FV built, 49 images verified.
- **Debug log**: `SiliciumPkg.dsc.inc` sets `SerialPortLib` to `FrameBufferSerialPortLib`
  (`PcdFrameBufferDelay` 1000 µs per line here), so the DEBUG build already draws the UEFI log on
  `Display_Reserved` (`0xFC800000`). On the phone, ABL leaves the panel scanning out the splash
  rectangle only if it does not power the panel down before `fastboot boot`.

### Driver workarounds

`SmBiosTableDxe` is removed from `metroid.fdf` (same reason as ios-hyper's 2026-12-15 popsicle
change). ios-hyper's popsicle binary workarounds were ported to the Nothing 261127 drivers in
[`uefi/patches/`](../uefi/patches/README.md); each site is byte-checked and maps onto the same
code structure: `SPMIDxe` arbiter-config routine returns success, `ButtonsDxe` key id 1 maps to
Enter, `UsbConfigDxe` skips the guarded IOMMU attach, `UsbMsdDxe` zeroes the first command byte,
`PmicDxeLa` nops the first three calls of the four-call init wrapper, `TzDxeLA` sets the
`LoadSecureApps` done byte at `0xF5B0`, and `UFSDxe` gets the three OnePlus patch sites plus an
`.extra` PE section trampoline (`155,648` → `159,744` B). All patched `.efi` blobs are embedded
whole in `FVMAIN.Fv`. The two other popsicle `PmicDxeLa` routines (SDAM boot-error check and ADC
bring-up) were **not** ported: Nothing's `PmicDxeLa` is a different build without those
OnePlus/Oplus routines, so there is no verified equivalent site.

Cross-check from `refs/driver-ref/`: the OnePlus 15 (`infiniti`) drivers in Mu-Silicium's
`Binaries/` and metroid's drivers share most code (`match.py`); `uefi-port-patches.py` in report
mode could not port them automatically (offsets/context differ), hence the manual port. Tips on
the patches: `SPMIDxe` `0x2E98` (function prologue → `mov w0,wzr; ret`), `ButtonsDxe` `0x3860`
(`mov w8,#0xd; b 0x3818`), `UsbConfigDxe` `0x4C90` (`b 0x4CB4`), `UsbMsdDxe` `0x403C`
(`mov w8,wzr`), `PmicDxeLa` `0x4164/0x416C/0x4174` (three `nop`s), `TzDxeLA` `0xF5B0` (`0x01`),
`UFSDxe` `0xAB80`, `0x10A80`, `0x11CB4` (+ `.extra` at `0x26000`).

### Images built for the first boot (private, under `refs/uefi-metroid-out/`)

| Directory / file | What it is | Size | SHA-256 |
| --- | --- | --- | --- |
| `diag-sec/Mu-metroid-sec.img` | `-DPOPSICLE_SEC_PROBE=1`: SEC fills `Display_Reserved` white, waits 10 s, PSCI resets; SmBiosTableDxe removed, XNU Payload reserved, no driver patches | 2,023,424 | `9b825a8ac30f0a4910fd47822aa8b984da1ca6d3deac0056f305b39b6451469e` |
| `diag-log/Mu-metroid-log.img` | `PcdFrameBufferDelay=30000`, SmBiosTableDxe removed, XNU Payload reserved, raw 261127 drivers | 2,023,424 | `7f93e7108c61f3f54e9707499db21f7d83e3a087febce9114fadfed6597bd4c4` |
| `core/Mu-metroid-core.img` | SmBiosTableDxe removed, XNU Payload reserved, raw drivers, delay 1000 | 2,023,424 | `d45723cc118fa9c8387931cb573d1be7fa2cebf89a6eed83d8fdf14c09b101a4` |
| `patched/Mu-metroid-patched.img` | SmBiosTableDxe removed + all `uefi/patches/` drivers, XNU Payload reserved, delay 1000 | 2,023,424 | `e2b455d0569e3b56b74de16e091f112068eac8ffa679e8d7f79aff97c3f05c06` |
| `diag-log-patched/Mu-metroid-log-patched.img` | as patched + `PcdFrameBufferDelay=30000` | 2,023,424 | `72b08dfb38fd0d15f8412bf24bb0f69bc67780054a5e53db568eef25522a3b0e` |
| `hakios/boot.img` | full HakiOS boot image: Android boot v4, BootShim + FD + XNUP payload + live DTB | 9,146,368 | `6f880579a7d7ec1fe93d739689eadc2854c93f50d5a2f1091a9f6e79db6802a7` |
| `hakios/metroid.payload` | XNUP: `loader.efi` 463,360 B (PE base `0xE8000000`, `PAYLOAD_BASE=0xE4000000`), `kernel` 20,128,504 B, `cmdline` (`phone_first`) | 20,592,120 | `3233a9c194546c006123c2cabac6d72b4a5d076ce198dcb1a3c4435bf1947606` |
| first build `Mu-metroid.img` | original (SmBiosTableDxe still present, raw drivers, before XNU Payload reservation) | 2,027,520 | `b85f6aa2a9dfbebdefd8ac680488b3b2e24164b910df6ade0753afd91dca11c1` |

Each small image passed the same structural check as the first build: gzip kernel = `BootShim.bin`
+ `SILICIUM_UEFI.fd`, appended bytes = `fdt-live.dtb`, FD exactly 3 MB. Final FD hashes:
`4a805b2d…64cdb` (core/diag raw, size 3,145,728) and `160bd9f1…c3ec` (patched/hakios);
`hakios/BootShim.bin` 176 B sha256 `45de63f1…909647`.

### HakiOS boot image wired (2026-12-16, offline)

- Payload/loader bases chosen and checked free against live DT `reserved-memory`, ABL
  `Final RAM Partitions` and `MemoryMapLib`: **`PAYLOAD_BASE = 0xE4000000`** (64 MB;
  `0xE4000000..0xE8000000`) and **loader base `0xE8000000`**.
- `MemoryMapLib` now reserves `{"XNU Payload", 0xE4000000, 0x04000000, ... Reserv}`;
  `uefi/patches/metroid-xnuloader.patch` changes `XnuLoader.h`'s `XNU_PAYLOAD_BASE` from popsicle's
  `0xE0600000` to `0xE4000000` (compiled into `BdsDxe.efi`: the binary has the `0xE4000000` literal,
  none for `0xE0600000`).
- BootShim compiled with `-DPAYLOAD_BASE=0xE4000000`: disassembly now has the FD copy loop to
  `0xA7100000` (`0x300000` bytes) and after it the `XNUP` check + payload copy loop to
  `0xE4000000` (`mov x5, #0xe4000000` at `0x84`). Loader linked with
  `LOADER_CFLAGS="-DPAYLOAD_BASE=0xE4000000ULL" LOADER_BASE=0xE8000000` (PE ImageBase
  `0xE8000000`, embeds `metroid`); `kernel` contains the 20,128,504 B `mach.development.bcm2837`
  (SHA-256 `7c95519a…c2f9cd2`).
- Fork `namvunhatle/ios-hyper` commit `17a234f`: loader knows boards by framebuffer base **and**
  size (`fb-width`/`fb-height`; metroid `0xFC800000`, 1260×2800 vs popsicle wildcard at the same
  base) and `mkboot.py` writes Android boot header **v4** (4096-page, signature block 4096 zeros).
  `board.dts` now carries `loader { fb-base = <0xFC800000>; fb-width = <1260>; fb-height = <2800>; }`
  and `uefi { fd-base = <0xA7100000>; fd-size = <0x300000>; header-version = <4>; }`.
- Full build: `make loader` (with `LOADER_CFLAGS="-DPAYLOAD_BASE=0xE4000000ULL"
  LOADER_BASE=0xE8000000`), BootShim with `PAYLOAD_BASE`, then
  `python3 tools/image.py build --board metroid --uefi DIR --out OUT` (DIR has `SILICIUM_UEFI.fd`,
  `BootShim.bin`, `device-tree.dtb`) produces `boot.img` + `metroid.payload` + manifest;
  manifest now records `code.changed: false` at fork commit `17a234f`.
- `hakios/boot.img` verified: header v4 (`kernel_size` 9,132,331, `ramdisk_size` 5 `dummy`,
  `header_size` 1584, `signature_size` 4096); gzip kernel decompresses to `BootShim.bin` (176 B) +
  FD (3,145,728 B) + `metroid.payload` (20,592,120 B) + 8 zero pad; appended FDT is exactly
  `fdt-live.dtb` (738,235 B, `d00dfeed`); payload magic `XNUP`, size 20,592,112, entries
  `loader.efi`/`kernel`/`cmdline` parse cleanly. `tools/image.py verify` (fork commit `6922690`
  adds the header v4 reader) reports `metroid, 17a234f, phone_first: as its manifest says`.
  The private build inputs are beside it in `refs/uefi-metroid-out/hakios-uefi-inputs/`
  (`BootShim.bin`, `SILICIUM_UEFI.fd`, and the built `loader.efi` 463,360 B SHA-256
  `3eaa7678…98aa26`).

### QEMU checks of the phone payload (2026-12-16)

The exact `metroid.payload` (phone `loader.efi` built with `PAYLOAD_BASE=0xE4000000`, kernel,
`phone_first` cmdline) boots in QEMU `virt` when the payload is also mapped at the address the
loader reads: `tools/qemu-kernel.sh --image` maps it at `0xF0000000`, so pass one extra loader
device line. Evidence logs are in `refs/qemu-tests/`.

```sh
tools/qemu-kernel.sh --image refs/uefi-metroid-out/hakios/metroid.payload \
  --seconds 45 --until 'platform qemu-virt' \
  --qemu "-device loader,file=$PWD/refs/uefi-metroid-out/hakios/metroid.payload,addr=0xE4000000,force-raw=on"
```

- Log shows `platform qemu-virt`, payload entries `loader.efi`/`kernel`/`cmdline`, then
  `Darwin Kernel Version 12377.121.6 … DEVELOPMENT_ARM64_BCM2837` and VM bootstrap messages.
- The payload extracted from the private personalized image (`refs/hakios-personalized/boot.img`
  → `metroid.mine.payload`) gives 4 entries (`identity` `0x189c` B), loader line
  `identity: from the payload (t8030, 828x1792)` and kernel line `GenericARMPE: platform "N104AP"`.
  That confirms the placeholder loader + payload identity path works in QEMU, not only statically.
- `make qemu` itself uses the loader at `arch/arm64/boot/loader.efi`; after the metroid rebuild
  that file has `PAYLOAD_BASE=0xE4000000`, while the script's own synthetic payload is at
  `0xF0000000`, so the loader prints `no payload at e4000000 (magic 0)` and holds in USB recovery.
  Use a default-address loader alongside it (`refs/qemu-tests/loader-qemu.efi`, PE base
  `0xA1000000`, SHA-256 `a31d51aa…0eaa33`):
  `QEMU_LOADER=.../loader-qemu.efi make qemu` → exit 0 (2026-12-16: boot script all `ok`,
  `qemu_post_test` 34 tests / 1422 checks passed / 0 failed, SMP 4+1 CPUs `ok`; log
  `refs/qemu-tests/qemu-make-20261216.log`). Plain `make qemu` with the metroid loader in the VM
  hits the `no payload at e4000000` case above. Full Darwin user space in QEMU is not reachable
  from this tree alone: its image scripts need the unpublished `darwin-renoir` tree and an
  unpacked IPSW.

### Staged for real Darwin (private, 2026-12-16)

- The Apple identity was extracted from `refs/iPhone12,1_27.0_24A437_Restore.ipsw`
  (`Firmware/all_flash/DeviceTree.n104ap.im4p`, LZFSE) with `ipsw img4 im4p extract` to
  `refs/iphone-identity/DeviceTree.bin` (234,956 B). None of Apple's data is in the repo or in
  `hakios/boot.img`; keep the directory and the images below private.
- `mkidentity.py --blob` made the 6,300 B payload identity `refs/iphone-identity/identity.bin`
  (SHA-256 `40731d49…0ff7020c`). `tools/image.py personalize` on `hakios/boot.img` produced
  `refs/hakios-personalized/boot.img` (SHA-256 `c1835cff…f62bffc`) that adds the `identity` entry
  to the XNUP payload (4 entries: `loader.efi`, `kernel`, `cmdline`, `identity`; loader still built
  with the placeholder, kernel and `phone_first` cmdline unchanged, boot header v4, appended DTB
  equals `fdt-live.dtb`). The published `hakios/boot.img` hash and `tools/image.py verify` result
  are unchanged; use the personalized copy for Darwin runs on this phone.

### Still open offline

- Real run: `fastboot boot` + screen photo + `nt_uefi` log (bootloader unlock still pending).
  Suggested order after unlock: `diag-sec` → `diag-log`/`diag-log-patched` →
  `patched/Mu-metroid-patched.img` → `hakios/boot.img` (G3) → `refs/hakios-personalized/boot.img`
  (G4, carries the `n104ap` identity).

## What a port needs (as built)

From ios-hyper's `uefi/build.sh` and `Documentation/porting.md` (step 2):

1. **Mu-Silicium at a pinned commit**, with its submodules, plus the port's patches
   (`mu-silicium.patch`: BootShim payload copy to a reserved RAM address, Sec, BootManager,
   XnuLoader, `<device>.toml`; `mu-basecore.patch`).
2. **A platform package** (`Platforms/Nothing/metroidPkg` or `sunPkg`) containing:
   - `DeviceBuild.py`, `<name>.dsc/.dec/.fdf`
   - `Include/{APRIORI,DXE,RAW}.inc`
   - `Library/MemoryMapLib` — the phone's memory map (`FD_BASE` = `0xA7000000`, `FD_SIZE`, reserved
     ranges): draft from the bootloader log above
   - `Library/ConfigurationMapLib`
   - `FdtBlob/<device>.dtb` — the phone's device tree (`phone-live.dtb` / `metroid-merged.dtb` pending
     live check)
   - `Binaries/` — UEFI drivers extracted from the phone's own current `uefi_a` partition (the
     260924 set is already extracted; pull the 261127 slot a one) and patched for this port
     (ios-hyper uses `tools/ios-hyper/phone/uefi-extract.py`, `uefi-port-patches.py`,
     `uefi-patch-pmic.py`, `uefi-patch-tz.py`). Vendor files, never committed.
   - A UFS driver that sees the phone's storage (ios-hyper uses a patched `UFSDxe` from Silicium's
     Device-Binaries; metroid's own `UFSDxe` is in hand).
3. **Boot shim** with a reserved payload/loader base. Popsicle uses loader `0xE8000000`, payload
   `0xE0600000`; for metroid a region must be chosen that does not collide with DT reserved memory
   (plenty appears free inside the `0xA7000000` UEFI region and elsewhere — to confirm before building).
4. **Board values**: `fd-base = 0xA7000000`, `fd-size` (0x300000 when our FD is built),
   `header-version = 4`, `fb-base = 0xFC800000` candidate, and `fastboot getvar product` once read.
   Read 2026-12-16: `product: sun` (not `metroid`), `unlocked: no`, `secure: yes`, `current-slot: a`,
   `variant: SM8 UFS`, `partition-type:uefi: raw`, `partition-size:uefi: 0x500000`.

## What can be done without the phone

- Clone Mu-Silicium at ios-hyper's pin in the VM and confirm it builds for an existing Nothing package
  (`pong`/`spacewar`) on ARM64 — validates the toolchain before any metroid code.
- Draft `metroidPkg` from `popsiclePkg` + `pongPkg`/`spacewarPkg`: `MemoryMapLib` from the bootloader
  log, `Include/*.inc` from our 175-file driver list, `DeviceBuild.py`, `.dsc/.dec/.fdf`.
- Study `uefi-port-patches.py`/`uefi-patch-pmic.py`/`uefi-patch-tz.py` to see which patches the
  metroid drivers need (they were written for popsicle's binaries; every driver version differs —
  e.g. metroid's `PmicDxeLa`, `UFSDxe`, `ButtonsDxe`, `UsbConfigDxe`, `UsbMsdDxe`, `SPMIDxe`).
- Inspect `uefi_a/b` FV for the Nothing additions (`NT_DeviceInfoDxe`, raw `uefiplat` settings) and
  where `QcomBds` looks for boot images.

## What needs the phone

- Current build's `uefi_a` and slot partitions (`scripts/pull-phone.sh OUT --partitions`), `fastboot getvar` values.
- Bootloader unlock (owner confirms it can be unlocked) and `fastboot boot` of the built image.
- Every test run: `fastboot boot` + screen/photo + UEFI log. Debug builds mirror ios-hyper's
  `UEFI_DIAG=sec` (paint screen) and `UEFI_DIAG=log` (draw debug log on screen) ideas; the phone's
  `nt_uefi` bootloader log may also capture messages on failure.

## Open questions

- ~~Do our 261127 `uefi_a` drivers differ from the 260924 set?~~ Yes — pulled: 91/175 files differ
  (same names, rebuilt Nov 27 2026); use `refs/uefi-current-extracted/` for `Binaries/`.
- Which vendor drivers need popsicle-like binary patches, and do the stock drivers boot unpatched
  under Mu-Silicium first?
- Loader/payload base addresses that survive `fastboot boot`/ABL on SM8735 (no boot yet).
- Framebuffer base: confirm `0xFC800000` (`splash_region`) from the running loader. The running
  Android kernel (boot log 2026-12-16) maps `splash_region` `0xfc800000..0xff2fffff` (44,032 KiB)
  as non-reusable and the panel runs 1260×2800 at 120/90 fps; the loader's own line is still to see.
- How the loader reaches UFS during bring-up (vendor `UFSDxe` vs Silicium's patched one).
