# ios-nothing

iOS 27 (Darwin 27) on the **Nothing Phone (3)** (`metroid`, Qualcomm SM8735 / Snapdragon 8s Gen 4),
next to Nothing OS. A port of [ios-hyper](https://github.com/melvincarroz/ios-hyper) to a second
Qualcomm phone.

> **Status: UEFI images, HakiOS kernel/loader and a full HakiOS boot image built and checked offline — nothing has run on the phone yet (2026-12-16).**
> The Mu-Silicium UEFI package for the phone (`uefi/metroidPkg`) builds (`SILICIUM_UEFI.fd` and
> boot v4 images), with `SmBiosTableDxe` removed, ios-hyper's driver workarounds ported to the
> phone's 261127 drivers and the XNU payload region reserved (`uefi/patches/`). Diagnostic images
> for the first boot and the wired `hakios/boot.img` (BootShim + FD + XNUP payload + DTB) are kept
> outside the repo (`docs/uefi.md`). The HakiOS kernel and loader build on ARM64 and pass the QEMU
> tests (`docs/offline-prep.md`); nothing has been booted on the phone yet (bootloader unlock
> pending). It needs an unlocked bootloader; use everything at your own risk.

## The phone

| | |
| --- | --- |
| Model | Nothing Phone (3) |
| Codename | `metroid` (board `arbok`) |
| SoC | Qualcomm SM8735 (Snapdragon 8s Gen 4), platform `tuna` / `sun` |
| GPU | Adreno 825 |
| Display | AMOLED (BOE RM692J0), **2800 × 1260** (portrait 1260 × 2800), 10-bit, **120 Hz** — live DT timings 120 / 90 / 60 Hz (`timing@0/1/2`), DSC command mode; active area 70 × 154 mm from DT; 460 dpi (community recovery config) |
| Kernel | GKI 6.6 (`NothingOSS/android_kernel_msm-6.6_nothing_sm8735`) |
| Nothing OS builds | phone runs `C5.0-261127-1550` (slot `_a`); offline images analysed from `Metroid_C5.0-260924-2115` (slot b of the Dec 5 backup matched it) |
| Quirks | Glyph Matrix (489 LEDs per Nothing's public spec; `Nothing,matrix_leds_spi` in DT), A/B + dynamic partitions, boot image header v4 |

More detail and where each fact comes from: [docs/hardware.md](docs/hardware.md).

## Status

| Gate | What | State (2026-12-16) |
| --- | --- | --- |
| G0 | Offline groundwork: firmware, kernel source, package skeleton, Linux ARM64 build env, repo/CI | **Done** — stock images + OTA `vendor`/`odm` extracted and verified, merged `phone.dts` built, `metroid` package passes `tools/boards.py check`, VM has the full toolchain (theos, Rust 1.99.1 + iOS target, `ipsw`, IPSW 24A437 verified), stock `uefi.img` drivers extracted, **`metroidPkg` for Mu-Silicium built** (`uefi/metroidPkg`, `SILICIUM_UEFI.fd` 3,145,728 B + `Mu-metroid.img` 2,027,520 B, 49 images verified) and rebuilt with `SmBiosTableDxe` removed + driver workarounds ported (`Mu-metroid-patched.img` 2,023,424 B, SHA-256 `e2b455d0…f05c06`); offline verification + diag images in `docs/uefi.md`; `make check` on the ARM64 VM passes (exit 0) after fork fixes (`ed020c1`, `1f72a1c`) |
| G1 | Phone data: bootloader unlock, pull live FDT/UEFI/firmware with temp root, DSU check | **In progress** — live FDT, cmdline and props pulled on build `C5.0-261127-1550` (slot `_a`, `dtbo_idx=145`; `compare` identical; panel `rm692j0` confirmed); all nine current slot a partitions pulled and analysed (`uefi_a` rebuilt Nov 27, `dtbo_a` 149 overlays, `vendor_boot_a`, `boot_a`, `init_boot_a`, `vbmeta_a`, `xbl_a`, `abl_a`, `bluetooth_a` with WCN7750 BT patch/NVM extracted); **`gsi_tool` present, `status` normal, `com.android.dynsystem` installed**; `fastboot getvar`: `product: sun`, `unlocked: no`, `slot: a`, `secure: yes`, variant `SM8 UFS`, `uefi` partition raw `0x500000`; current `nt_uefi`/`nt_kmsg`/`uefivarstore` pulled, boot log confirms `splash_region` `0xfc800000..0xff2fffff`, PMIC arbiter v7, FTS/FocalTech, TFA986x, Adreno825, 4 cameras, AW9380x/haptic_hv. Still to do: bootloader unlock |
| G2 | UEFI (Mu-Silicium port for SM8735 / `metroid`) starts with `fastboot boot` | **Images built, not yet run on the phone** — `metroidPkg` (derived from upstream onyxPkg, SM8735/Bonito) builds cleanly on ARM64; original `Mu-metroid.img` and the current `Mu-metroid-core.img` / `Mu-metroid-patched.img` (SmBios removed, driver workarounds ported) plus `diag-sec` / `diag-log` release images are ready in `refs/uefi-metroid-out/`; blocked on bootloader unlock (`ro.boot.flash.locked=1` at last pull). FD base for the custom build `0xA7100000`, `FD_SIZE 0x300000`; stock FD was `0xA7000000`; `Display_Reserved` = DT `splash_region` `0xFC800000` (`docs/uefi.md`) |
| G3 | HakiOS loader + kernel log on the phone's screen (`phone_first`) | **Kernel, loader, full boot image and QEMU tests done offline; not yet on the phone** — HakiOS kernel 20,128,504 B (SHA-256 `7c95519a…c2f9cd2`, board table metroid/popsicle/qemu-virt), loader 463,360 B (PE base `0xE8000000`, `PAYLOAD_BASE=0xE4000000`); `make qemu` exit 0 (boot script, 34 kernel tests / 1477 checks, SMP tests); payload/loader wiring done (`XnuLoader.h`, `MemoryMapLib` `XNU Payload`, BootShim `PAYLOAD_BASE`, boot v4 `mkboot.py`, loader fb-width/height discriminator) → `hakios/boot.img` 9,146,368 B (SHA-256 `6f8805…6802a7`) + `metroid.payload` 20,592,120 B (`docs/uefi.md`); the private `n104ap` identity blob is staged for later Darwin (personalized `boot.img` 9,150,464 B, kept out of git); waiting on bootloader unlock |
| G4 | First Darwin frame (software drawing, `gpu=0`) | Not started |
| G5 | Input and display: touch, buttons, brightness, thermal, CPU frequency, battery | Not started |
| G6 | Radios and peripherals: Wi-Fi/BT (WCN7750), modem, sound (WCD939x codec + 2× TFA98xx amps; WSA/SoundWire path disabled in DT), cameras, GPU (Adreno 825), Awinic AW86938 haptics, sensors, Glyph Matrix | Not started |
| G7 | Persistent install: DSU storage, slot B boot menu, updates, rollback | Not started |

"Seen on the phone", "passes host checks" and "compiles" are kept apart on purpose; nothing in the
table above claims more than has been verified.

Phone data is already pulled: with Nothing OS running, USB debugging on and temp root granted to
"Shell", `./scripts/pull-phone.sh ../refs/phone-pull --partitions` copied the live device tree,
cmdline, properties and the current build's slot partitions (read-only, out of the repository).
The next phone-side step is unlocking the bootloader and trying the first UEFI image with
`fastboot boot` (built outside the repo; see [uefi/README.md](uefi/README.md) and issue #11).

## What you will need (once there is something to boot)

- **Nothing Phone (3)** with an **unlocked bootloader** (required for `fastboot boot`; unlocking wipes
  the phone) and USB debugging; temp root (KernelSU/Magisk) for copying the phone's own firmware files.
- **A Linux build machine** (x86-64 or ARM64; on an Apple-silicon Mac, Ubuntu inside OrbStack/UTM).
  Upstream ios-hyper expects about 80 GB free disk, 16 GB RAM and a first build of 1–2 hours.
- **Apple's iOS 27.0 (24A437) IPSW for the iPhone 11 (`iPhone12,1`)** — taken from Apple on your own
  machine; never committed here.
- Upstream ios-hyper also lists theos with the iPhoneOS 16.5 SDK, Rust 1.99.1 with the iOS target,
  Go 1.26+ and `ipsw` 3.1.746+.

Do not flash anything from this repository yet; nothing here has been booted on a phone.

## How this repository relates to ios-hyper

The kernel, loader, drivers, Darwin user-land builders and boot-image tools come from
[ios-hyper](https://github.com/melvincarroz/ios-hyper) (itself built on HakiOS). This repository keeps
only what belongs to the Nothing Phone (3):

| Path | Contents |
| --- | --- |
| `board.dts`, `soc.dtsi` | The HakiOS device package: what the phone has and where its SoC's blocks are |
| `uefi/` | Mu-Silicium platform package `metroidPkg`, `metroid.toml` and build recipe ([uefi/README.md](uefi/README.md)); vendor `Binaries/metroid` and the DT blob stay out of the repo |
| `docs/` | [Porting plan](docs/plan.md), [hardware profile](docs/hardware.md), [UEFI notes](docs/uefi.md), [offline groundwork](docs/offline-prep.md) |
| `scripts/` | Repository checks and reproducible release packaging |
| `.github/` | CI checks, tag-driven release workflow, issue templates |
| `images/` | Published boot images — empty until something boots |
| `BUILDING.md` | How this package is built with the kernel repository |

The port follows ios-hyper's `Documentation/porting.md` and HakiOS's "a phone's own repository" layout:
`make phone FROM=<this repository> DEVICE=metroid` in a checkout of the kernel repository.

## Contributing

Issues and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md). Never commit firmware,
device-tree dumps, Apple files or device identities; `./scripts/check-repo.sh` and CI enforce it.

## Credits and licence

This port stands on ios-hyper by Melvin Carroz and contributors, HakiOS, Project Silicium's
Mu-Silicium, NothingOSS kernel sources, Nothing Archive and community LineageOS trees for `metroid`.
See [NOTICE.md](NOTICE.md). This repository's own work is MIT ([LICENSE](LICENSE)).

Nothing of Apple's, Nothing's or Qualcomm's is in this repository. This is an unofficial, experimental
project, not affiliated with or endorsed by Nothing, Apple or Qualcomm.
