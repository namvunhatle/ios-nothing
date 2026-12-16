# UEFI driver patches for `Binaries/metroid`

The platform package builds the phone's own UEFI drivers (extracted from `uefi_a` of
`C5.0-261127-1550` into `Binaries/metroid/`). ios-hyper's popsicle port carries binary workarounds
for the same vendor drivers; this directory ports the ones that map onto metroid's driver versions.
`patch-metroid-drivers.py` edits a copy of the extraction in place and checks every site's stock
bytes before writing, so a different driver build is refused rather than mispatched.

All five PE images have `PointerToRawData == VirtualAddress`, so the offsets below are both virtual
addresses and file offsets.

| Driver | Offset (261127) | Stock → patched | Purpose |
| --- | --- | --- | --- |
| `SPMIDxe` | `0x2E98`, 8 B | `stp x29,x30,[sp,#-0x30]!; stp x22,x21,[sp,#0x10]` → `mov w0,wzr; ret` | Bypass the per-bus SPMI arbiter configuration routine (returns `EFI_SUCCESS`), as in the OnePlus driver patch |
| `ButtonsDxe` | `0x3860`, 8 B | `mov w8,#0x102; b 0x37bc` → `mov w8,#0xd; b 0x3818` | Key id 1 reports Enter (Unicode `0x0D`) instead of scan code `0x102`; the stack key record at `[x29,#0x18..0x1b]` is zeroed at entry |
| `UsbConfigDxe` | `0x4C90`, 4 B | `cbz w8, 0x4CB4` → `b 0x4CB4` | Always skip the guarded IOMMU attach call for the USB core ("USB3" string) |
| `UsbMsdDxe` | `0x403C`, 4 B | `mov w8,#0x80` → `mov w8,wzr` | Zero the first command byte built in the CBW/command builder (was `0x80`) |
| `PmicDxeLa` | `0x4164`, `0x416C`, `0x4174`, 4 B each | `bl` → `nop` | Skip the first three sub-init calls in the four-call status wrapper, keeping the fourth; same three-nop point of the OnePlus/ios-hyper wrapper patch |
| `TzDxeLA` | `0xF5B0`, 1 B | `0x00` → `0x01` | Mark the QseeCom secure-app setup (`LoadSecureApps`, called once from `0x3020`) as already done, so it does not try to load CommonLib/Keymaster from storage |
| `UFSDxe` | `0xAB80`, 8 B | `bl 0xC33C; cbnz` → `mov x1,#1; bl 0xC468` | At the `w20 == 0xD0` power-mode branch, call `0xC468(x19, 1)` unconditionally and continue |
| `UFSDxe` | `0x10A80`, 4 B | `ldrb w8,[x0,#0x4A9]` → `mov w8,wzr` | Skip the flag-guarded path in the procedure at `0x10A68` |
| `UFSDxe` | `0x11CB4`, 4 B | `bl 0x1161C` → `b 0x26000` | Route the second `0x1161C` call through a trampoline in a new `.extra` PE section (file grows from 155,648 to 159,744 B, `SizeOfImage` `0x26000` → `0x27000`) |
| `UFSDxe` | `.extra` at `0x26000` | new 44 B code | `x1=0; 0x10A68(x19,0)`; on failure `0xF12C(x19, err)` and return error; on success `0x1161C(x19)` and resume at `0x11CB8` |

The `UFSDxe` trampoline calls the metroid equivalents of the functions the OnePlus patched driver
uses (`0x12A5C`, `0x13608`, `0x10E3C` there → `0x10A68`, `0x1161C`, `0xF12C` here). Its call site
context and the three target functions match the OnePlus code (`0x97`–`1.00` mnemonic-sequence
similarity).

## Not ported

`uefi-patch-pmic.py` in ios-hyper also patches two other popsicle `PmicDxeLa` routines (the
"SDAM BOOT Error Code" routine and the ADC bring-up routine). Nothing's `PmicDxeLa` (278,528 B) is
a different build without those OnePlus/Oplus routines, so there is no verified metroid site for
them; they are left untouched. The on-screen debug build (`diag-log`) is meant to show whether
PMIC init needs another patch on this phone.

## HakiOS payload base: `metroid-xnuloader.patch`

ios-hyper's `mu-silicium.patch` adds `XnuLoader.h` with popsicle's payload address
`0xE0600000`. Metroid's payload lives at **`0xE4000000`** (64 MB, inside ABL's available
`0xE2320000..0xFF800000`, free of DT reserved-memory and of every `MemoryMapLib` region). After
applying ios-hyper's Mu-Silicium patch, apply `metroid-xnuloader.patch` in the Mu-Silicium tree:

```sh
cd Mu-Silicium && git apply <repo>/uefi/patches/metroid-xnuloader.patch
```

It changes only `XNU_PAYLOAD_BASE` in `Silicon/Silicium/SiliciumPkg/Library/BootManagerLib/XnuLoader.h`
to `0xE4000000ULL`; the payload copy loop in `BootShim.S` is enabled at build time with
`-DPAYLOAD_BASE=0xE4000000` (the `BootShim.bin` for `hakios/boot.img` is compiled with
`make REQUIRES_KERNEL_HEADER=1 FD_BASE=0xA7100000 FD_SIZE=0x300000 CFLAGS="--target=aarch64-linux-gnu -DPAYLOAD_BASE=0xE4000000"`),
and the loader is linked with `LOADER_CFLAGS="-DPAYLOAD_BASE=0xE4000000ULL" LOADER_BASE=0xE8000000`.
`MemoryMapLib` reserves the same range as `{"XNU Payload", 0xE4000000, 0x04000000, ... Reserv}`.
`metroid-xnuloader.patch` is not a driver patch; `patch-metroid-drivers.py` only edits the
extracted drivers in `Binaries/metroid/`.

## How to use

```sh
# on a copy of the extracted drivers (never edit the only copy):
cp -r Binaries/metroid Binaries/metroid-patched
python3 uefi/patches/patch-metroid-drivers.py Binaries/metroid-patched
# build with Binaries/metroid-patched copied to Mu-Silicium/Binaries/metroid
```

The resulting `Mu-metroid-patched.img` is built with:
- `SmBiosTableDxe` removed from `metroid.fdf` (same reason as ios-hyper 2026-12-15: it crashed the
  UEFI before the boot menu with changed clock/DDR drivers; unused);
- all patches above applied;
- DEBUG target, so `FrameBufferSerialPortLib` draws the UEFI log on the splash framebuffer
  (`0xFC800000`, 1260×2800×32 bpp).

Private build outputs (not in the repository) are under `refs/uefi-metroid-out/`; see
[`docs/uefi.md`](../../docs/uefi.md) for hashes and the diagnostic images.
