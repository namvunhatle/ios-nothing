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

## What a port needs

From ios-hyper's `uefi/build.sh` and `Documentation/porting.md` (step 2):

1. **Mu-Silicium at a pinned commit**, with its submodules, plus the port's patches
   (`mu-silicium.patch`: BootShim payload copy to a reserved RAM address, Sec, BootManager,
   XnuLoader, `<device>.toml`; `mu-basecore.patch`).
2. **A platform package** (`Platforms/Nothing/metroidPkg` or `sunPkg`) containing:
   - `DeviceBuild.py`, `<name>.dsc/.dec/.fdf`
   - `Include/{APRIORI,DXE,RAW}.inc`
   - `Library/MemoryMapLib` — the phone's memory map (`FD_BASE`, `FD_SIZE`, reserved ranges)
   - `Library/ConfigurationMapLib`
   - `FdtBlob/<device>.dtb` — the phone's device tree
   - `Binaries/` — UEFI drivers **extracted from the phone's own `uefi` partition** and patched for
     this port (ios-hyper uses `tools/ios-hyper/phone/uefi-extract.py`, `uefi-port-patches.py`,
     `uefi-patch-pmic.py`, `uefi-patch-tz.py`). These are the vendor's files and are never committed.
   - A UFS driver that can see the phone's storage (ios-hyper uses a patched `UFSDxe` from Silicium's
     Device-Binaries).
3. **Boot shim** with a reserved payload address (ios-hyper uses `0xE0600000` payload base and
   `BOOT_SHIM`/`BootShim.bin`; convention for the loader).
4. **Popsicle-style `ios-hyper.conf` values** for metroid: `FD_BASE`, `FD_SIZE`, header version 4,
   fastboot product name, framebuffer base reported by the loader.

## What is already in hand offline

- **Stock `uefi.img`** from Nothing OS 5.0 (`image-firmware.7z`): 2,797,568 bytes, SHA-256
  `77de75d4bf83b22d9f5a61cac17ed2ada9f1453ec6ccaa4f41af580823b9be04`, ELF64 ARM, Qualcomm UEFI
  ("UEFI DXE", "Sec.efi", "DxeCore.efi" strings). Kept at `refs/fw-out/uefi.img` (never committed).
- **The vendor UEFI drivers are already extracted** with ios-hyper's
  `tools/ios-hyper/phone/uefi-extract.py` (it opens the ELF's LZMA-compressed inner firmware volume):
  **175 files, 12 MB**, laid out like Mu-Silicium's `Binaries/<device>/` tree under
  `refs/uefi-extracted` (never committed):

  | Group | Modules seen |
  | --- | --- |
  | Storage / bus | `UFSDxe`, `SdccDxe`, `SPIDxe`, `I2CDxe`, `QupDxe`, `GpiDxe`, `TLMMDxe`, `HSUartDxe`, `SerialPortDxe` |
  | Display / UI | `DisplayDxe`, `FontDxe`, `ButtonsDxe`, `SimpleTextInOutSerialDxe`, `I2CHapticDxe` |
  | Power / clocks | `PmicDxe` (`PmicDxeLa`), `PmicGlinkDxe`, `ClockDxe`, `RpmhDxe`, `RscDxe`, `CmdDbDxe`, `PwrUtilsDxe`, `NpaDxe`, `VcsDxe`, `RPMH/RSC`, `SPMIDxe`, `TsensDxe`, `CPRDxe`, `DDRInfoDxe`, `QcomChargerDxe` (`QcomChargerDxeLA`), `ChargerExDxe`, `UsbPwrCtrlDxe` |
  | USB | `UsbInitDxe`, `UsbfnDwc3Dxe`, `UsbConfigDxe`, `UsbDeviceDxe`, `UsbBusDxe`, `UsbKbDxe`, `UsbMassStorageDxe`, `XhciDxe`, `XhciPciEmulationDxe` |
  | Trust / boot | `TzDxe` (`TzDxeLA`), `ScmDxeCompat`, `VerifiedBootDxe`, `ShmBridgeDxe`, `FeatureEnablerDxe`, `PILDxe`, `PILProxyDxe`, `QcomBds`, `BootloaderLoggingDxe`, `NT_DeviceInfoDxe` (Nothing's own), `QcomChargerApp`, `Ebl` |
  | Raw files | `BDS_Menu.cfg` (Qualcomm stock menu), 64 `Panel_*.xml` including **`Panel_rm692j0_120hz_fhd_plus_dsc_cmd.xml`**, `SecParti.cfg`, `uefiplat.cfg`/`uefipil.cfg` (now only deprecation notes pointing at device-tree UEFI configuration), `logo1.bmp` |

- **Panel configuration from the phone's own UEFI**: `Panel_rm692j0_120hz_fhd_plus_dsc_cmd.xml` —
  "RM692J0 Boe Single DSI DSC Command Mode Amoled Panel (1260x2800 24bpp)", horizontal porch
  32/16/16, vertical 40/40/4, 4 DSI lanes, DSC 1.1, slice 630×70 ×2 per packet, TE pin used.
- **Merged device tree** (`phone.dts`) and the Tuna `vendor_boot` bootconfig/cmdline.
- **Reserved memory and platform blocks** in `soc.dtsi` (GIC, UFS, SPMI, RPMH, TLMM); the splash
  region sits at `0xfc800000` (size `0x02b00000`) — the same address popsicle's loader reports for
  its framebuffer, which is a useful hint for `loader { fb-base }` once the loader runs.

## What can be done without the phone

- Study `pongPkg`, `spacewarPkg` and `popsiclePkg` side by side and draft `metroidPkg`'s layout.
- Study `arrange-phone-files.py`'s UEFI steps (`uefi-port-patches.py`, `uefi-patch-pmic.py`,
  `uefi-patch-tz.py`) and decide which of the extracted `metroid` drivers need the same patches
  (they were written for popsicle's binaries; every driver version differs).
- Find where SM8735's UEFI memory map / FD address live now that `uefiplat.cfg` is deprecated: the
  device tree's UEFI configuration node, the XBL log (`xbl_dtlog`), or the stock `boot.img`/`abl`
  data — probe candidates against `refs/fw-out/xbl.img`/`abl.img` strings offline.
- Clone Mu-Silicium at the pin used by ios-hyper inside the Linux VM and confirm it builds for an
  existing package (e.g. `pong`) on ARM64 — this validates the build toolchain before any metroid code.
- Draft the memory map from the kernel source (`tuna-reserved-memory.dtsi`) and the ABL/kernel logs
  available in the OTA payload; compare with the Linux/Android memory layout.
- Write the static checks and docs for the package.

## What needs the phone (or its firmware images)

- The `uefi` partition (its DXEs, ACPI tables, device tree) — readable with temp root
  (`/dev/block/by-name/uefi_a`) or from a stock firmware package.
- The actual memory map and `fastboot getvar` values.
- Every test run: `fastboot boot` + screen/photo + UEFI log. Debug builds mirror ios-hyper's
  `UEFI_DIAG=sec` (paint screen) and `UEFI_DIAG=log` (draw debug log on screen) ideas.

## Open questions

- Does the Nothing Phone (3) bootloader accept `fastboot boot` (unlocked)? Confirm before investing
  in the port.
- Which UEFI driver set does Nothing ship for SM8735 (UFS, USB, display, PMIC, buttons)?
- What is the `FD_BASE`/payload address that is RAM not used by firmware on this phone?
- How is UFS storage reached during UEFI (vendor UFSDxe vs standalone driver)?
