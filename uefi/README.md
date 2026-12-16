# metroidPkg — Mu-Silicium package for the Nothing Phone (3)

A platform package for [Project Silicium's Mu-Silicium](https://github.com/Project-Silicium/Mu-Silicium)
ported from upstream's `Platforms/Xiaomi/onyxPkg` (POCO F7, same SM8735 / Bonito SoC family) and
adjusted for `metroid` (Nothing Phone 3). BSD-2-Clause-Patent like Mu-Silicium; credits to Project
Silicium and the onyxPkg authors.

| File | Notes |
| --- | --- |
| `metroidPkg/metroid.dsc`, `metroid.fdf`, `metroid.dec` | Platform definition; includes `BonitoPkg/BonitoPkg.dsc.inc`; embeds the live device tree as `DeviceTreeBlob` |
| `metroidPkg/DeviceBuild.py` | Build entry (`PackagesSupported = metroidPkg`) |
| `metroidPkg/Include/{APRIORI,DXE,RAW}.inc` | Driver list from the phone's own UEFI driver set (the 7 onyx-only drivers removed); RAW includes `SecParti.cfg`, the 62 panel XMLs + `PanelSimConfig.csv`, `uefipil.cfg` |
| `metroidPkg/Library/MemoryMapLib` | Upstream onyx layout (UEFI FD at `0xA7100000`, size `0x300000`, stack `0xA760D000`) with `PIL_Reserved` extended to `0x88100000..0x9F880000` and `XNU Payload` reserved at `0xE4000000..0xE8000000` for the HakiOS payload |
| `metroidPkg/Library/ConfigurationMapLib` | Upstream onyx configuration map |
| `metroid.toml` | Boot shim config: `[uefi_fd] base = 0xA7100000, size = 0x300000`; boot image header v4, gzip kernel, append DTB |
| `patches/` | Ports of ios-hyper's vendor-driver workarounds onto metroid's 261127 drivers (`patch-metroid-drivers.py`), `metroid-xnuloader.patch` (HakiOS payload base `0xE4000000` in `XnuLoader.h`), and what was deliberately not ported |

## What is NOT in this repository (added locally at build time, never committed)

- `Binaries/metroid/` — 175 files extracted from the phone's own `uefi_a` partition with
  ios-hyper's `tools/ios-hyper/phone/uefi-extract.py` (current build `C5.0-261127-1550`, rebuilt
  Nov 27 2026). Put them at `Mu-Silicium/Binaries/metroid/`.
- `FdtBlob/metroid.dtb` and `Resources/DTBs/metroid.dtb` — the phone's live FDT
  (`/sys/firmware/fdt`, pulled with `scripts/pull-phone.sh`); the `.gitignore` keeps `*.dtb` out.

## Build (Linux ARM64 VM, iOS-hyper's Mu-Silicium pin/patches)

```sh
# Mu-Silicium at ios-hyper's pin 7a2ada19841a129f86fb791c0b9a710436c849a4 with its patches
# (ios-hyper: uefi/build.sh --fetch), plus its Python venv:
cd Mu-Silicium && python3 -m venv .venv && .venv/bin/pip install -r pip-requirements.txt
# copy this package + metroid.toml + Binaries/metroid + FDT blobs into the Mu-Silicium tree:
#   uefi/metroidPkg/      -> Platforms/Nothing/metroidPkg/
#   uefi/metroid.toml     -> Resources/Configs/metroid.toml
#   Binaries/metroid/     -> Binaries/metroid/
#   live fdt              -> Platforms/Nothing/metroidPkg/FdtBlob/metroid.dtb and Resources/DTBs/metroid.dtb
# after ios-hyper's Mu-Silicium patch is applied, apply the metroid payload-base patch too:
#   git -C Mu-Silicium apply <repo>/uefi/patches/metroid-xnuloader.patch
export CLANGPDB_AARCH64_PREFIX=aarch64-linux-gnu-
.venv/bin/python3 Platforms/Nothing/metroidPkg/DeviceBuild.py --update -t DEBUG
.venv/bin/python3 build_uefi.py -d metroid -r DEBUG
```

Linux ARM64 quirks found on Ubuntu 26.04:

- `stuart_update` needs **`mono-devel`** (NuGet runs `NuGet.exe` through mono).
- `mu_nasm` (NuGet, window/x86-64 only) cannot be installed on ARM64; it is not needed for the
  AArch64 CLANGPDB build. Move `Mu_Basecore/BaseTools/Bin/nasm_ext_dep.yaml` aside before
  `--update`/build.

## Builds (2026-12-16, DEBUG, 49 images verified each)

The first build, before any metroid driver was touched (`SmBiosTableDxe` still in the FDF):

| File | Size | SHA-256 |
| --- | --- | --- |
| `SILICIUM_UEFI.fd` | 3,145,728 (0x300000) | `15e2289ebe2de456e632356f9d8097d8cf515bc78c56fb572428e7cb8e370e17` |
| `Mu-metroid.img` (Android boot v4, BootShim + FD) | 2,027,520 | `b85f6aa2a9dfbebdefd8ac680488b3b2e24164b910df6ade0753afd91dca11c1` |

Final build (2026-12-16): `SmBiosTableDxe` removed, `MemoryMapLib` reserves `XNU Payload`
(`0xE4000000`, `0x04000000`) and `XnuLoader.h` is built for that payload base via
`patches/metroid-xnuloader.patch`. Separately with `uefi/patches/patch-metroid-drivers.py`
applied to `Binaries/metroid`:

| File | Size | SHA-256 |
| --- | --- | --- |
| `SILICIUM_UEFI.fd` (SmBiosTableDxe removed, XNU Payload reserved, raw drivers) | 3,145,728 | `4a805b2daa35bb618dd12dda3d6f0b7cc86356924afe05d86d8894d1a6864cdb` |
| `Mu-metroid-core.img` (same package, raw drivers, delay 1000) | 2,023,424 | `d45723cc118fa9c8387931cb573d1be7fa2cebf89a6eed83d8fdf14c09b101a4` |
| `SILICIUM_UEFI.fd` (patched drivers) | 3,145,728 | `160bd9f173031877ba87421ea41df2387f4bee719a3afdb150b8e1e905efc3ec` |
| `Mu-metroid-patched.img` (patched drivers, delay 1000) | 2,023,424 | `e2b455d0569e3b56b74de16e091f112068eac8ffa679e8d7f79aff97c3f05c06` |
| `hakios/metroid.payload` (XNUP: loader.efi + kernel + cmdline) | 20,592,120 | `3233a9c194546c006123c2cabac6d72b4a5d076ce198dcb1a3c4435bf1947606` |
| `hakios/boot.img` (Android boot v4: BootShim + FD + payload + DTB) | 9,146,368 | `6f880579a7d7ec1fe93d739689eadc2854c93f50d5a2f1091a9f6e79db6802a7` |

A third set of private diagnostic images (same package, no driver patches unless marked) is
described in [docs/uefi.md](../docs/uefi.md#offline-verification-2026-12-16): `diag-sec`
(SEC paints the splash framebuffer white, waits 10 s, PSCI reset) and `diag-log` (debug log drawn
on screen, 30 ms/line), plus `diag-log-patched` (same log with the patched drivers). All five
`Mu-metroid-{core,patched,sec,log,log-patched}.img` images are 2,023,424 B after the final
rebuild; their hashes are in docs/uefi.md.

Every small image's kernel is gzip(BootShim + FD) followed by the live `fdt-live.dtb`, byte for
byte; `hakios/boot.img`'s kernel is gzip(BootShim(176 B, `PAYLOAD_BASE=0xE4000000`) + FD +
XNUP payload + 8 zero pad) followed by the live FDT, header v4, ramdisk `dummy`.

Upstream `onyx` was built first as a toolchain check: `Mu-onyx.img` 1,740,800 B, build Success.

**Not yet tried on the phone**: the bootloader was locked (`unlocked: no`) when checked;
`fastboot boot` of a diagnostic image first, then `Mu-metroid-patched.img`, then
`hakios/boot.img` is the next step after unlock. Artifacts are kept outside the repository in
`refs/uefi-metroid-out/`.
