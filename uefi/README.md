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
| `metroidPkg/Library/MemoryMapLib` | Upstream onyx layout (UEFI FD at `0xA7100000`, size `0x300000`, stack `0xA760D000`) with `PIL_Reserved` extended to `0x88100000..0x9F880000` to cover metroid's reserved subsystem memory |
| `metroidPkg/Library/ConfigurationMapLib` | Upstream onyx configuration map |
| `metroid.toml` | Boot shim config: `[uefi_fd] base = 0xA7100000, size = 0x300000`; boot image header v4, gzip kernel, append DTB |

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
export CLANGPDB_AARCH64_PREFIX=aarch64-linux-gnu-
.venv/bin/python3 Platforms/Nothing/metroidPkg/DeviceBuild.py --update -t DEBUG
.venv/bin/python3 build_uefi.py -d metroid -r DEBUG
```

Linux ARM64 quirks found on Ubuntu 26.04:

- `stuart_update` needs **`mono-devel`** (NuGet runs `NuGet.exe` through mono).
- `mu_nasm` (NuGet, window/x86-64 only) cannot be installed on ARM64; it is not needed for the
  AArch64 CLANGPDB build. Move `Mu_Basecore/BaseTools/Bin/nasm_ext_dep.yaml` aside before
  `--update`/build.

## Result of the first build (2026-12-16, DEBUG, 49 images verified)

| File | Size | SHA-256 |
| --- | --- | --- |
| `Build/metroidPkg/DEBUG_CLANGPDB/FV/SILICIUM_UEFI.fd` | 3,145,728 (0x300000) | `15e2289ebe2de456e632356f9d8097d8cf515bc78c56fb572428e7cb8e370e17` |
| `SILICIUM_UEFI.fd-bootshim` | 3,145,840 | `a939597d0070c95b625ada3c06965a01a987342ca11d37c2897fe904f0f392b1` |
| `SILICIUM_UEFI.fd-bootshim.gz` | 1,273,757 | `409ed5b91d077c9e12145262e08f5170135ae5bd9fb21f42d5c28cf7be5487d0` |
| `Mu-metroid.img` (Android boot v4, BootShim + FD) | 2,027,520 | `b85f6aa2a9dfbebdefd8ac680488b3b2e24164b910df6ade0753afd91dca11c1` |

Upstream `onyx` was built first as a toolchain check: `Mu-onyx.img` 1,740,800 B, build Success.

**Not yet tried on the phone**: the bootloader was locked (`ro.boot.flash.locked=1`) when last
checked; `fastboot boot Mu-metroid.img` is the next step after unlock. Artifacts are kept outside
the repository in `refs/uefi-metroid-out/`.
