# Porting plan

Goal: Darwin 27 (iOS 27, iPhone 12,1 user space) on the **Nothing Phone (3)**
(`metroid`, SM8735), started from RAM with `fastboot boot` first, next to
Nothing OS. The long-term shape is the same as [ios-hyper](https://github.com/melvincarroz/ios-hyper):
a boot menu that starts either Nothing OS or iOS, with iOS living in a DSU
storage area of its own.

This is a port to a different SoC (SM8735 vs SM8850) and a different board, so
it is done in gates: each gate has something to see on the phone before the
next one is attempted. The gates mirror ios-hyper's `Documentation/porting.md`.

## Gates

| Gate | What it means | Milestone |
| --- | --- | --- |
| G0 — Offline groundwork | Firmware and kernel source studied, package started, Linux build environment works, UEFI port scoped | `v0.1` |
| G1 — Phone data | Bootloader unlocked, temp root pulls the phone's own files (live FDT, UEFI drivers, firmware, calibration), DSU availability checked | `v0.1` |
| G2 — UEFI starts | Mu-Silicium port for SM8735/metroid runs from `fastboot boot` and puts something on screen | `v0.1` |
| G3 — Loader and kernel log | HakiOS loader runs, kernel boots with `phone_first` (one core, no hardware), log returns through the loader, framebuffer shows Darwin's log | `v0.1` |
| G4 — First Darwin frame | Software-drawn Darwin reaches launchd and SpringBoard (`gpu=0`) | `v0.1` |
| G5 — Input and display | Touch, buttons, brightness, thermal, CPU frequency, battery | `v0.2` |
| G6 — Radios and peripherals | Wi-Fi, Bluetooth, modem, sound, cameras, GPU (Adreno 825), haptics, sensors, Glyph Matrix | `v1.0` |
| G7 — Persistent install | DSU image on the phone's storage, slot B boot menu, update path, rollback | `v1.0` |

## Work breakdown (all tracked as issues)

### Offline (no phone needed)

- [x] Clone ios-hyper as the kernel/port reference
- [x] Create the `metroid` device package skeleton with `tools/device.py init`
- [x] Obtain the Nothing OS 5.0 boot/firmware images and the kernel source (full OTA extracted)
- [x] Set up the Linux ARM64 build machine (OrbStack, Ubuntu 26.04) with base toolchain and theos
- [x] Extract `dtbo`, `vendor_boot`, `boot`, `init_boot`, `vbmeta*` and the 26 firmware partitions
- [x] Decompile the merged phone device tree (Tuna base + Tuna QRD overlay 145) and run
      `boards.py new metroid --soc sm8735 --dts phone.dts`
- [x] Fill `soc.dtsi` (clock offsets from `gcc-tuna.c`/`dispcc-tuna.c`, GIC, SPMI, RPMH, TSENS,
      UFS, EPSS + domain-cores, MPIDR, TLMM) and pass `tools/boards.py check`
- [x] First hardware profile from the merged tree + kernel source (see `docs/hardware.md`)
- [x] Finish the hardware/driver gap matrix (see docs/hardware.md; remaining unknowns listed there)
- [x] First `make check` run in the ARM64 VM (2 failing host tests + mutate.sh to investigate → issue #15)
- [x] `make check` on the ARM64 VM passes (exit 0) after ios-hyper fork fixes for tiny host waits and
      GCC's missing `__builtin_arm_rsr64` (commits `ed020c1`, `1f72a1c`)
- [x] Install Rust iOS target, `ipsw`, qemu-user/gcc-aarch64-linux-gnu, download + verify the iOS 27 IPSW
- [x] Pull the `vendor`/`odm` blobs from the full OTA and identify cameras, sensors, GPU firmware, WLAN configs
- [x] Build `metroidPkg` for Mu-Silicium on ARM64 (`uefi/metroidPkg`, docs/uefi.md): onyx reference
      build + metroid build Success, `SILICIUM_UEFI.fd` 3,145,728 B + `Mu-metroid.img` 2,027,520 B
      (DEBUG, 49 images verified) in `refs/uefi-metroid-out/`
- [x] Rebuild with `SmBiosTableDxe` removed and port the applicable ios-hyper/OnePlus driver
      workarounds (`uefi/patches/`) → `Mu-metroid-patched.img` 2,023,424 B (SHA-256
      `e2b455d0…f05c06`), plus private `diag-sec` / `diag-log` / `diag-log-patched` images and
      memory-map/boot-image checks in docs/uefi.md
- [x] Build the HakiOS kernel and loader on ARM64 and pass `make qemu` (34 kernel tests, 1477
      checks, SMP and boot scripts); wire payload base `0xE4000000` / loader base `0xE8000000`
      into `XnuLoader.h`, `MemoryMapLib`, BootShim and boot v4 `mkboot.py`; resolve the popsicle
      fb-base collision with loader `fb-width`/`fb-height`; build `hakios/boot.img` 9,146,368 B
      (SHA-256 `6f8805…6802a7`) in docs/uefi.md
- [x] Repository infrastructure: CI, release workflow, issue templates, milestones, issues

### Needs the phone

- [x] Pull live FDT, `/proc/cmdline` and properties with temp root + adb (`scripts/pull-phone.sh`):
      live FDT compares identically to the offline merged tree; cmdline confirms panel `rm692j0`;
      `ro.boot.dtbo_idx=145`; running build `C5.0-261127-1550`, slot `_a`
- [x] Audio calibration (ACDB) and sensor configs — already available offline from the OTA `vendor` image
- [ ] Confirm bootloader unlock state: `fastboot getvar` 2026-12-16 gives `product: sun`, `unlocked: no`,
      `current-slot: a`, `slot-count: 2`, `secure: yes`, `variant: SM8 UFS`, `partition-type:uefi: raw`,
      `partition-size:uefi: 0x500000`; unlock still pending
- [x] Analyse the 2026-12-05 full partition backup (slot b = 260924, older slot a): UEFI FD base
      `0xA7000000`, stock FD `0x2A8000`, 12 GB RAM, AW86938 haptic, bootloader memory map (docs/uefi.md)
- [x] Pull the running build's slot partitions (`boot_a`, `dtbo_a`, `init_boot_a`, `uefi_a`,
      `vbmeta_a`, `vendor_boot_a`, `xbl_a`, `abl_a`, `bluetooth_a`): Desktop/dump of 2026-12-16
      analysed; current `uefi_a` driver set extracted (Nov 27 rebuild); WCN7750 BT patch/NVM
      (`ornbtfw10.*`, `ornnv10.bin`) extracted from `bluetooth_a`
- [ ] Modem/DSP partitions of the current build if needed later (dec 5 backup has older slot a)
- [x] Check whether Nothing OS 5.0 ships `gsi_tool` (DSU support): `/system/bin/gsi_tool` present,
      `gsi_tool status` → `normal`, `com.android.dynsystem` installed (2026-12-16)
- [ ] Try the UEFI image with `fastboot boot`
- [ ] Each hardware bring-up gate after G2

## Risks and unknowns

Bootloader unlock is not counted as a risk: the phone's owner confirms it can be unlocked (tracked
in issue #8 only for the procedure and the recorded `fastboot getvar` values).

| Risk | Why it matters | What reduces it |
| --- | --- | --- |
| No UEFI port exists for SM8735 / `sun` / `tuna` | Nothing starts without a UEFI; Mu-Silicium has Nothing packages only for `pong` (SM8475) and `spacewar` (SM7325) | Build from the existing packages, the phone's own UEFI drivers and kernel/ABL information; debug with `UEFI_DIAG` style probes on the phone |
| UEFI port may stall | No public Mu-Silicium package exists for SM8735 / `tuna` / `sun`; memory map, FD base and framebuffer base have to be found and debugged on the phone | Use the stock `uefi.img` drivers already extracted, Nothing's pong/spacewar packages and popsicle's package as templates, `fastboot boot` + on-screen UEFI probes for the debug loop |
| Hardware is largely different from popsicle | Popsicle drivers that are phone-specific (modem, camera, Wi-Fi "peach", audio DSP, GPU 840, rear display) cannot be assumed to run on metroid | Identify parts from the OTA and kernel source first; reuse only "data" drivers and matching "part" drivers |
| Apple Silicon Linux build is untested upstream | ios-hyper was built on x86-64 Ubuntu / WSL2 | Run `make check` and the generic builds in the ARM64 VM early; fix small issues as they appear |
| Disk space on the build Mac | ios-hyper needs ~80 GB free; the Mac has ~108 GB total free | Delete the OTA zip after extraction; keep caches small; consider an external drive |
