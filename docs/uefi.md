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

- `refs/phone-backup/uefi_b.img` — slot b's `uefi_a/b` partition (5,242,880 B; 260924 build);
  its first 2,797,568 bytes are byte-identical to the OTA `uefi.img` (SHA-256 `77de75d4…`), and
  `uefi-extract.py` gives the same 175 files as `refs/uefi-extracted/`.
- `refs/phone-backup/uefi_a.img` — the older slot a build (differs from 260924 in 91 of 175
  extracted driver files); the phone now runs slot `_a` on build `C5.0-261127-1550`, so the current
  `uefi_a` still has to be pulled from the phone (`scripts/pull-phone.sh OUT --partitions`).
- `refs/phone-backup/nt_uefi.img` — 64 MB Nothing partition `NOTING_RKL_V0` holding the rotating
  bootloader logs (128 boots: PBL/SBL, XBL, UEFI DXE, ABL/BDS). **Contains device identifiers
  (serial, ECID, JTAG ID): never commit or share it**; only the non-identifying facts below are in
  this document.
- `~/Downloads/partitions_backup` — the full 5.1 GB partition backup taken 2026-12-05
  (114 files). Slot mapping found by hashing:

  | Slot in backup | Build | Evidence |
  | --- | --- | --- |
  | `_b` (boot_b, dtbo_b, vendor_boot_b, uefi_b) | **C5.0-260924-2115** | boot_b SHA-256 = OTA boot.img (`65f8995d…`), dtbo_b = OTA dtbo.img (149 overlays), vendor_boot_b = OTA vendor_boot.img (`46f2ad4a…`), uefi_b prefix = OTA uefi.img (`77de75d4…`) |
  | `_a` (old slot before the 261127 update) | older build (kernel `6.6.127-android15-8-g1a9b880d342b-ab15218529-4k`) | dtbo_a has 127 overlays (Nothing overlay with matrix_leds + focaltech at index **123**), uefi_a differs (91/175 files) |

  The live pull today says the phone runs slot `_a`, build `C5.0-261127-1550`, `ro.boot.dtbo_idx=145`
  (149-overlay layout). So slot a was overwritten after Dec 5; the partition backup is useful for
  analysis but the **current** `uefi_a`, `dtbo_a`, `vendor_boot_a`, `boot_a` must be pulled from the
  phone for the port.

### Settled from the ELF and the bootloader log

| Item | Value | Source |
| --- | --- | --- |
| **UEFI FD base** | **`0xA7000000`** | `uefi_b.img` ELF64 has one `PT_LOAD`: paddr/vaddr `0xA7000000`, file offset `0x1000`, filesz = memsz `0x2A8000`; FV starts at +`0x1000`; bootloader log shows `Sec.efi` loaded at `0x0A7001000` on every logged boot |
| Stock FD image size | `0x2A8000` (2,785,280 B) | FV length in the ELF; partition is 5,242,880 B |
| `Sec.efi` / `DxeCore.efi` load addresses | `0xA7001000` / `~0xD73CB000`–`0xD73C4000` (varies per boot) | log lines ` - 0x0A7001000 [ 1236] Sec.efi`, ` - 0x0D73CB000 [ 1346] DxeCore.efi` |
| UEFI version | `6.0.260924.BOOT.MXF.2.5.1-00294-PAKALA-1`, built `Sep 24 2026 21:54:43` | log; loader build `Sep 24 2026 21:36:26` |
| Platform / chip | `QRD` subtype `0`, `SM8735` ver `1.1`, SKU ID `2`, P_Code `1`; PBL variant `SocBonitoLAA` | log |
| RAM (this phone) | **Installed 12288 MB** (`0x300000000`), available 11982 MB (`0x2ECE3E000`), memory base `0x80000000`; DDR up to 4224 MHz, current 2096 MHz | log (the phone is the 12 GB variant) |
| Storage | UFS, SKhynix `HN8T174EJKX075`, firmware `A304` | log |
| Haptic part | **Awinic AW86938** (`I2CHapticDxe: detected aw86938`, driver v1.5.0); `f0=1711` Hz, `f0_pre=1700`, cal limits 1445–1955, cal data `0x03`; SMEM params `0x6AF 0x6CC 0x3 0x153 0x115 0xE1`; exposed on the cmdline as `haptic.uefi_f0=1711 haptic.uefi_f0_calidata=3` | log + live cmdline |
| xbl / abl | `xbl_a.img` (6,291,456 B) is an ELF32 **RISC-V** binary; `abl_a.img` (8,388,608 B) an ELF32 ARM binary | `file`; xbl_config `0x578312ff…`, devcfg `0xe358ad06…` |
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

- Extracted from the stock `uefi.img` / `uefi_b.img` with ios-hyper's
  `tools/ios-hyper/phone/uefi-extract.py` (opens the ELF's LZMA-compressed inner firmware volume):
  **175 files** under `refs/uefi-extracted/` (260924 = slot b) and `refs/uefi-backup-extracted/`
  (older slot a, 91 files different).

  | Group | Modules seen |
  | --- | --- |
  | Storage / bus | `UFSDxe`, `SdccDxe`, `SPIDxe`, `I2CDxe`, `QupDxe`, `GpiDxe`, `TLMMDxe`, `HSUartDxe`, `SerialPortDxe` |
  | Display / UI | `DisplayDxe`, `FontDxe`, `ButtonsDxe`, `SimpleTextInOutSerialDxe`, `I2CHapticDxe` |
  | Power / clocks | `PmicDxe` (`PmicDxeLa`), `PmicGlinkDxe`, `ClockDxe`, `RpmhDxe`, `RscDxe`, `CmdDbDxe`, `PwrUtilsDxe`, `NpaDxe`, `VcsDxe`, `SPMIDxe`, `TsensDxe`, `CPRDxe`, `DDRInfoDxe`, `QcomChargerDxe` (`QcomChargerDxeLA`), `ChargerExDxe`, `UsbPwrCtrlDxe` |
  | USB | `UsbInitDxe`, `UsbfnDwc3Dxe`, `UsbConfigDxe`, `UsbDeviceDxe`, `UsbBusDxe`, `UsbKbDxe`, `UsbMassStorageDxe`, `XhciDxe`, `XhciPciEmulationDxe` |
  | Trust / boot | `TzDxe` (`TzDxeLA`), `ScmDxeCompat`, `VerifiedBootDxe`, `ShmBridgeDxe`, `FeatureEnablerDxe`, `PILDxe`, `PILProxyDxe`, `QcomBds`, `BootloaderLoggingDxe`, `NT_DeviceInfoDxe` (Nothing's own), `QcomChargerApp`, `Ebl` |
  | Raw files | `BDS_Menu.cfg` (Qualcomm stock menu), 64 `Panel_*.xml` including **`Panel_rm692j0_120hz_fhd_plus_dsc_cmd.xml`**, `SecParti.cfg`, `uefiplat.cfg`/`uefipil.cfg` (deprecation notes only, configuration moved to device tree), `logo1.bmp` |

- **Panel configuration from the phone's own UEFI**: `Panel_rm692j0_120hz_fhd_plus_dsc_cmd.xml` —
  "RM692J0 Boe Single DSI DSC Command Mode Amoled Panel (1260x2800 24bpp)", horizontal porch
  32/16/16, vertical 40/40/4, 4 DSI lanes, DSC 1.1, slice 630×70 ×2 per packet, TE pin used.
- **Device configuration** (`uefiplat.cfg`/`uefipil.cfg`) is now only a pointer to device-tree UEFI
  configuration; the phone's UEFI settings live in its DT/FV.
- **Merged device tree**, live FDT (`phone-live.dts`) and `soc.dtsi` blocks (GIC, UFS, SPMI, RPMH,
  TLMM, GIC redistributor details).

## What a port needs (still to build)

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

- Do our 261127 `uefi_a` drivers differ from the 260924 set we extracted? (Pull them from the phone.)
- Which vendor drivers need popsicle-like binary patches, and do the stock drivers boot unpatched
  under Mu-Silicium first?
- Loader/payload base addresses that survive `fastboot boot`/ABL on SM8735 (no boot yet).
- Framebuffer base: confirm `0xFC800000` (`splash_region`) from the running loader.
- How the loader reaches UFS during bring-up (vendor `UFSDxe` vs Silicium's patched one).
