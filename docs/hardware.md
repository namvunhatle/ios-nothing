# Hardware profile — Nothing Phone (3) (`metroid`)

Everything here is either **verified from a named source** or explicitly marked **to confirm on the
phone**. Values that come from the phone's own live device tree or firmware replace this text as they
are extracted.

## Identity

| Field | Value | Source |
| --- | --- | --- |
| Model | Nothing Phone (3), model **A024** | vendor `build.prop` (`ro.product.vendor.model=A024`) |
| Device codename | `metroid` (`ro.product.vendor.device=Metroid`, `ro.product.board=sun`) | Nothing Archive, LineageOS device trees, vendor `build.prop` |
| Board name | `arbok` | vendor `lib64/camera/*arbok*` module names; kernel source `tuna-arbok-common-overlay.dtsi`; LineageOS `build_tuna_dtb.sh` |
| SoC | SM8735 (Snapdragon 8s Gen 4) | `NothingOSS/android_kernel_msm-6.6_nothing_sm8735` description |
| Platform / DTS family | `tuna` (clock headers use `sun` names) | kernel source `tuna.dtsi`, `gcc-tuna.c` |
| GPU | **Adreno 825** (`qcom,gpu-model = "Adreno825"`) | live `phone-live.dts` (and merged `phone.dts`) |
| Display | AMOLED (BOE RM692J0), **2800 × 1260** (portrait 1260 × 2800), 10-bit (30 bpp), **120 Hz** — live DT timings 120 / 90 / 60 Hz (`timing@0/1/2`); active area 70 × 154 mm from DT (≈ 6.6" diagonal); 460 dpi from the community recovery config (`TARGET_SCREEN_DENSITY`; its `TW_FRAMERATE=144` is not the panel refresh rate) | live `phone-live.dts` panel node `rm692j0`; UEFI panel XML; cmdline |
| Stock OS analysed offline | **Nothing OS 5.0**, build `Metroid_C5.0-260924-2115` for the OTA / image bundles | Nothing Archive release notes |
| Phone actually running | **Nothing OS 5.0 `C5.0-261127-1550`** (Android 17; system fingerprint `Nothing/Metroid/Metroid:17/CQ2A.260522.002-CP2A.260605.016/2611271550:user/release-keys`, vendor fingerprint `Nothing/Metroid/Metroid:15/AQ3A.250924.001/2611271550:user/release-keys`), slot `_a`, SKU `ROW`, temp root via adb | live pull `refs/phone-pull/props.txt` (2026-12-16) |
| RAM / storage (this phone) | **12 GB RAM variant** (UEFI log: installed 12288 MB, available 11982 MB; memory base `0x80000000`); UFS SKhynix `HN8T174EJKX075`, firmware `A304` | bootloader log in `refs/phone-backup/nt_uefi.img` |
| Kernel | GKI 6.6 (`NothingOSS/..._sm8735`, branch `sm8735/v/mr`) | kernel repo |

## Images analysed (all matched the published SHA-256 list)

| Image | Size | SHA-256 | What it is |
| --- | --- | --- | --- |
| `boot.img` | 100,663,296 | `65f8995d0c82ce0f…` | stock boot (header v4) |
| `dtbo.img` | 50,331,648 | `838ca4f47cf07b1b…` | 149 DTBO overlays (36,691,683 B table) |
| `vendor_boot.img` | 100,663,296 | `46f2ad4a180a7c63…` | vendor_boot v4: 9,065,539-byte ramdisk, 8,293,868-byte DTB section, bootconfig |
| `init_boot.img` | 8,388,608 | `6554b818cc81008e…` | init_boot |
| `vbmeta*.img` | 8,192 / 4,096 / 4,096 | see hash list | verification blocks |
| `uefi.img` | 2,797,568 | `77de75d4bf83b22d…` | Qualcomm UEFI (ELF64 ARM, "UEFI DXE") from the phone's firmware set |
| Full OTA zip (`Metroid_C5.0-260924-2115.zip`) | 7,705,325,772 | `1db1ae7925fb134f…` | payload.bin stored; `vendor` (4,488,921,088 B, EROFS) and `odm` (1,134,592 B, EROFS) extracted offline and inspected; zip deleted afterwards to save disk |

### How the merged `phone.dts` was made (offline, without the phone)

1. `vendor_boot.img` → DTBs at its DTB section are **19 concatenated FDTs** (Kera, Sun, SunP, Tuna,
   Tuna 7, TunaP). The Tuna base is #16: **`Qualcomm Technologies, Inc. Tuna SoC`** (496,557 bytes).
2. `dtbo.img` → 149 overlays. Overlay **145** is `Qualcomm Technologies, Inc. Tuna QRD`
   (`qcom,board-id = <0x0b 0x00>`) and is the only one with Nothing's retail parts:
   `focaltech,fts_ts` touch and `Nothing,matrix_leds_spi`. The other Tuna overlays are the generic
   MTP/CDP/RCM/ATP reference boards.
3. `fdtoverlay -i tuna.dtb -o metroid-merged.dtb dtbo/145.dtb`, then `dtc -I dtb -O dts` →
   36,075-line `phone.dts`. **Not committed** (`.gitignore`); the live FDT was later pulled from the
   phone (`/sys/firmware/fdt`) and compared with `tools/boards.py compare` (see below).

Caveat: the LineageOS `build_tuna_dtb.sh` notes that the shipped DTB also folds in 15 subsystem
device-tree packages (camera, audio, display, GPU, DSP, IPA, NFC, fingerprint...) that are not in
the plain Tuna base. Camera sensor and some audio nodes may therefore be missing from the merged
offline tree; the live FDT is the final word.

## Live phone pull (2026-12-16)

Read-only pull with `scripts/pull-phone.sh` (temp root + adb); files in `refs/phone-pull/` (never committed):

| File | Size / SHA-256 | What it settles |
| --- | --- | --- |
| `fdt-live.dtb` | 738,235 B / `8589fa71…34a99d` | Live device tree from `/sys/firmware/fdt`: root **`Qualcomm Technologies, Inc. Tuna QRD`**, `qcom,board-id = <0x0b 0x00>` — the retail Nothing overlay. Decompiled to 35,802 lines |
| `cmdline-live.txt` | 1,116 B | `msm_drm.dsi_display0=qcom,mdss_dsi_rm692j0_120hz_fhd_plus_dsc_cmd` — **panel confirmed by the running kernel**; also `haptic.uefi_f0_calidata=3 haptic.uefi_f0=1711` (latest boot 2026-12-16 reports `haptic.uefi_f0=1714`, calidata `3`), `erofs.reserved_pages=128`, `console=ttynull`, `bootconfig` |
| `props.txt` | 609 B | `ro.boot.dtbo_idx=145` — **confirms overlay #145 (`Tuna QRD`) is the one the bootloader applies**; `ro.boot.slot_suffix=_a`; `ro.boot.boot_devices=soc/1d84000.ufshc`; `ro.boot.verifiedbootstate=green` and `ro.boot.flash.locked=1` (bootloader still locked at pull time); model `A024`, board `sun`; build `C5.0-261127-1550` |

`tools/boards.py compare metroid --dts phone-live.dts` gives the same result as against the offline
merged tree: **35 values as in the tree, 1 intentional difference (`pins { tlmm }`, the generator's
`lpi_pinctrl` quirk), 12 not in any tree** (clock offsets, I/O window, measurements). The package needs
no change from the live tree. The live FDT is slightly smaller than the offline `fdtoverlay` merge
(738,235 vs 764,368 B); it carries `__symbols__` but no overlay fixup nodes, and comes from the newer
`261127` build than the `260924` OTA images.

Confirmed by the live pull: overlay 145, panel `rm692j0`, focaltech touch coordinates 1260×2800 / IRQ
176 / reset 189 / serial engine `0xa90000`, `Nothing,matrix_leds_spi`, `awinic,haptic_hv@5A`,
`qcom,wcn7750`, WCD939x codec + TFA98xx amps (WSA884x / `wsa-macro` nodes disabled in DT),
PMK8550/PMXR2230/PON/RTC addresses and PMXR2230 flash LED module. Sensor/camera nodes are still not in
the live FDT (they come from vendor modules/overlays); their part numbers come from the `vendor`
image as recorded below.

The first pull left `refs/phone-pull/partitions/` empty (run without `--partitions`); the nine
current-build slot-a partitions were dumped separately from `~/Desktop/dump` (next section). The
bootloader reported `flash.locked=1` at pull time.

## Partition backup (2026-12-05, in `~/Downloads/partitions_backup`, 5.1 GB)

A full 114-file partition dump taken on the phone; findings (ELFs, bootloader logs, memory map, RAM,
UFS, haptic part) are in [uefi.md](uefi.md). Slot mapping by hash: slot **b** = build `260924`
(boot_b/dtbo_b/vendor_boot_b/uefi_b match the Nothing Archive OTA images), slot **a** = a build older
than 260924 (dtbo_a has 127 overlays, Nothing overlay at index 123; uefi_a has 91/175 drivers different
from 260924). Since the phone now runs build `261127` on slot `_a` with `dtbo_idx=145` (149-overlay
layout), slot a was updated after the backup: **the backup's slot-a images are stale**; the current
slot-a images were later dumped separately (next section). Small UEFI/boot-chain
partitions were copied to `refs/phone-backup/` (177 MB, never committed); the backup also holds
`modem_a/b`, `dsp_a/b`, `bluetooth_a/b`, `toolsfv`, `uefivarstore`, `spunvm`, `vm-bootsys_*`, `nt_*`
(and the rest of the Qualcomm/Nothing A/B firmware set).

Extra hardware level facts from the bootloader log: platform `QRD` subtype `0`, chip `SM8735` ver `1.1`,
SKU ID `2`, UEFI `6.0.260924.BOOT.MXF.2.5.1-00294-PAKALA-1` (Sep 24 2026), loader build Sep 24 2026.
`nt_uefi.img` holds device identifiers (serial/ECID/JTAG) — private, never commit or share.

### Current build `261127` slot `_a` dump (2026-12-16)

From `~/Desktop/dump`, copied to `refs/phone-current/` (247 MB):

| File | Size / SHA-256 | Facts |
| --- | --- | --- |
| `uefi_a.img` | 5,242,880 B / `9508a5c9c7301722…` | ELF64 `PT_LOAD` at `0xA7000000`, filesz/memsz `0x2A8000`, FV at +`0x1000` (same FD layout as 260924); rebuilt **Nov 27 2026**, `BOOT.MXF.2.5.1-00294-PAKALA-1`; 175 drivers extracted to `refs/uefi-current-extracted/` (91/175 files differ from 260924, same names) |
| `dtbo_a.img` | 52,428,800 B / `4c4bf125abf86e9f…` | **149 overlays**, Nothing overlay (matrix_leds + focaltech) at index **145** (312,309 B) — matches live `ro.boot.dtbo_idx=145` |
| `vendor_boot_a.img` | 100,663,296 B / `2378781d72564fb7…` | vendor_boot v4; ramdisk 9,081,813 B; DTB section 8,293,259 B = 19 FDTs |
| `boot_a.img` | 100,663,296 B / `0bf5a77011a17d37…` | header v4; kernel `6.6.127-android15-8-g48ecd0dc7be8-ab16146939-4k` |
| `init_boot_a.img` | 8,388,608 B / `933aae9bf7831c6e…` | Android bootimg v4 ramdisk (no kernel) |
| `vbmeta_a.img` | 65,536 B / `71b35a7a72b24021…` | `AVB0`, required 1.0, auth 576 B, aux 5,312 B, algo 2 (SHA256_RSA4096), flags 0, pubkey 1,032 B |
| `xbl_a.img` | 6,291,456 B / `079bd4aed24f2e87…` | ELF32 RISC-V; `QC_IMAGE_VERSION_STRING=BOOT.MXF.2.5.1-00294-PAKALA-1.118837.3` |
| `abl_a.img` | 8,388,608 B / `d709823baf3b005f…` | ELF32 ARM (ABL / UEFI boot loader stage) |
| `bluetooth_a.img` | 8,388,608 B / `84f9daab36f9539b…` | FAT16 partition (8 MB) containing `image/`: **`ornbtfw10.mbn`** (135,951 B), **`ornbtfw10.tlv`** (123,975 B), **`ornbtfw10.ver`** (`BTFW.ORNE.1.0.0-00178-PATCHZ-1.121929.3.177727.3_DEF`), **`ornnv10.bin`** (9,904 B NVM), files dated 2026-11-27; extracted copies in `refs/phone-current/bluetooth/` |

All nine current-slot files differ by SHA-256 from both the 260924 OTA images and the older slot a
in the Dec 5 backup — this is the build `261127` firmware set for the port.

Kernel build progression seen: old slot a `…-ab15218529-4k` → OTA 260924 `…-ab15756704-4k` → current
261127 `…-ab16146939-4k`.

## SoC blocks (from the merged `phone.dts` + NothingOSS kernel source)

Held against the phone's device tree by `tools/boards.py compare metroid --dts phone.dts`: 35 values
as in the tree, 1 intentional difference (`pins { tlmm }`, see below), 12 not in any tree (clock
offsets, I/O window, measurements).

| Item | Value | Where it comes from |
| --- | --- | --- |
| GICv3 | dist `0x17100000`, redist `0x17180000`, size `0x200000`, stride `0x40000` | `interrupt-controller@17100000` |
| CPU cores | 8, MPIDR `0x000`…`0x700` (linear), core-shift 8 | `cpu@0`…`cpu@700` |
| Small cores | mask `0x7f`: 7 × 1024 dmips, cpu7 = 1157 | `capacity-dmips-mhz` |
| EPSS | 4 domains: `0x17d91000`, `0x17d92000`, `0x17d93000`, `0x17d94000` | `qcom,cpufreq-hw` (`qcom,cpufreq-epss`) |
| CPU → freq-domain | cpu0-1 → 0; cpu2-4 → 3; cpu5-6 → 1; cpu7 → 2; groups = `2 3 2 1` cores in CPU order | `qcom,freq-domain` of each `cpu@` |
| GCC | `0x00100000`; `gcc_disp_ahb_clk` always-on at `0x27004` | `qcom,tuna-gcc`; `gcc-tuna.c` probe |
| DISPCC | `0x0af00000`; `disp_cc_mdss_core_gdsc` GDSCR `0x9000`; `disp_cc_mdss_ahb_clk` `0x80b0` | `qcom,tuna-dispcc`; `dispcc-tuna.c` |
| Display (MDSS/SDE) | `0x0ae00000` (mdp_phys), DSI0 `0x0ae94000`, intf1 `0x0ae36000` | `qcom,sde-kms`, DSI nodes |
| Pins (TLMM) | `0x0f100000` (node `0x0f000000` + `0x100000`; GPIO n at +`0x1000`·n) | `pinctrl@f000000` (`qcom,tuna-tlmm`, reg size 16 MiB) |
| PMIC arbiter | bus 0: core `0x0c400000`, cnfg `0x0c42d000`, chnls `0x0c500000`, obsrvr `0x0c440000`; bus 1 cnfg `0x0c432000` (disabled in tree) | `qcom,spmi@c42d000` / `@c432000` |
| Apps SMMU | `0x15000000` | `apps-smmu@15000000` |
| UFS host | `0x01d84000` (ice `0x01d88000`, mcq_sqd `0x01da5000`, mcq_vs `0x01da4000`) | `qcom,ufshc` |
| TSENS | 4 controllers at TM `0x0c228000`, `0x0c229000`, `0x0c22a000`, `0x0c22b000` | `tuna-thermal.dtsi` |
| RPMh apps RSC | `0x17a00000`, `tcs-offset 0xd00` | `apps_rsc: rsc@17a00000`, `drv@2` |
| RPMh cmd-db | `0x81c60000`, size `0x20000` | `aop_cmd_db_region@81c60000` |
| SMEM | `0x81d00000`, size `0x200000` (not yet in `ipc { }`) | `smem_region@81d00000` |
| Camera / GPU / Video / EVA / TCSR clocks | `0x0ade0000` / `0x03d90000` / `0x0aaf0000` / `0x0abf0000` / `0x01fbf000` | `tuna.dtsi` |
| Splash / reserved | `splash_region` `0xfc800000` size `0x02b00000`; `gunyah_hyp` at `0x80000000`; first free RAM starts above the reserved blocks listed in `reserved-memory` | live `phone-live.dts` (same values as merged `phone.dts`) |

Generator quirks found in `tools/boards.py new` (worth reporting upstream):

- `pins { tlmm }` was filled with `0x07760000` (the audio `lpi_pinctrl@07760000`, which matches the
  tool's `qcom,.*-pinctrl` pattern) instead of the TLMM. Corrected by hand to `0x0f100000`; the
  `compare` command still reports the tree as `0x07760000` for the same reason.
- The first panel in the tree (`rm692j0`) was picked; this is metroid's panel, confirmed by the live
  cmdline (`msm_drm.dsi_display0=qcom,mdss_dsi_rm692j0_120hz_fhd_plus_dsc_cmd`).
- The tool called the arbiter "version 7" from the two-bus node layout; the real version is read from
  the arbiter's version register by the drivers and has not been seen on a phone yet.

## Parts (from the Tuna QRD overlay, i.e. the retail Nothing layout)

| Part | What the tree says | Reuse in ios-hyper? |
| --- | --- | --- |
| Panel | `qcom,mdss_dsi_rm692j0_120hz_fhd_plus_dsc_cmd` — "rm692j0 amoled fhd+ 120hz cmd mode dsi boe panel with DSC", **command mode**, DSI0; live DT has three **1260×2800** timings — `timing@0/1/2` = 120 / 90 / 60 Hz — and brightness: `bl_ctrl_dcs`, min `10`, max `4095` (`0xfff`), `bl-inverted-dbv`, 2 bytes, MSB first; reset GPIO 14; physical 70×154 mm. **Confirmed twice**: by the running kernel's cmdline (`msm_drm.dsi_display0=qcom,mdss_dsi_rm692j0_120hz_fhd_plus_dsc_cmd`) and by the phone's own UEFI `Panel_rm692j0_120hz_fhd_plus_dsc_cmd.xml`: "RM692J0 Boe Single DSI DSC Command Mode Amoled Panel (1260x2800 24bpp)", 4 DSI lanes, DSC 1.1, slice 630×70 ×2, TE pin used | `backlight.c` type `dcs` + board values; `display-scan` data in `soc.dtsi` |
| Touch | **FocalTech** `focaltech,fts_ts` on SPI `qupv3_se4_spi` (`0xa90000`), IRQ GPIO 176, reset GPIO 189, max 10 fingers, panel 1260×2800, supplies `vdd` = L22B, `iovcc` = L1D; vendor firmware `firmware/focaltech_ts_fw_boe.bin` (147,456 B, BOE panel) | Candidates: `touch-ft3658u` (FocalTech on SPI) or `touch-ft5x06` (I2C, not this wiring); wiring still to be completed in `touch { }` |
| Haptics | **Awinic AW86938** — confirmed by the phone's own UEFI log: `I2CHapticDxe: detected aw86938` (driver v1.5.0), `f0=1711`, `f0_pre=1700`, cal limits 1445–1955, cal data `0x03` (latest boot 2026-12-16: `haptic.uefi_f0=1714`, calidata `3`). DT: `awinic,haptic_hv@5a` on I2C `i2c@89c000` (`qupv3_se15_i2c`, runtime `15-005a haptic_hv`, Android `haptic_hv` driver v1.9.0.8), reset GPIO 128, IRQ GPIO 175, AW869x configuration block; plus `qcom,hv-haptics@f000` in PMIH010x (`qcom-hv-haptics` registers input; calibrated-period fallback 5880 µs). A separate `awinic,aw9380x_cap@12` (runtime `8-0012 aw9380x_cap`, driver v0.5.1, inputs `aw9380x_0_ch0..ch11` + `_wear`) is a capacitive sensor, not the vibration motor | `haptic-aw86927` (AW86927) is the closest existing driver, same Awinic AW869x family — adapt for the AW86938 |
| Glyph Matrix | `Nothing,matrix_leds_spi` on SPI `qupv3_se10_spi` (`0x888000`), LDO enable on GPIO 79, pinctrl states `matrix_leds_power_on/off` | New driver (no rear display; this replaces popsicle's `rear-display`) |
| Flash LED / torch | **PMXR2230 flash module** `qcom,flash_led@ee00` (`compatible = "qcom,qti-pm8350c-flash-led"`, reg `0xee00`, `status = "ok"`, SPMI bus 0 slave 1 → peripheral `0x1ee`): 4 flash channels (`flash0..3`, max 1,500 mA), 4 torch channels (`torch0..3`, max 500 mA), 3 switches; temperature alarm `pmxr2230-temp-alarm@a00` (slave 1 → `0x10a`); `qcom,camera-flash0/2/3` reference its channels (`status = "ok"`). Candidate `torch { flash = <0x1ee>; alarm = <0x10a>; }` for `torch-pm8350c` — same peripheral numbers as popsicle's module, **not yet tried on hardware** | live DT `qcom,pmxr2230@1`; `drivers/board/torch.c` |

| Wi-Fi / Bluetooth | **WCN7750** ("kiwi WLAN"): `qcom,wcn7750`, `qcom,wcn7750-bt`, `qcom,btfmswr_slave`; BT reset = PM8550VS_G GPIO4 (PPID `1675` = 0x68b, reg 0x8b00), BT sw-ctrl = TLMM GPIO 80, bt-fmd clock = PM8550VS_G GPIO3, WLAN enable/reset = TLMM GPIO 35 (radio pins `<35 4 80>`). Vendor `firmware/wlan/qca_cld/` ships `wcn7750/` and `kiwi_v2/` config dirs (`WCNSS_qcom_cfg.ini`, `wlan_mac.bin`); WLAN firmware blobs sit in the phone's firmware partitions (`firmware_mnt` is empty in `vendor.img`). **BT firmware patch/NVM in hand** from `bluetooth_a` (FAT16): `ornbtfw10.tlv` (TLV patch), `ornbtfw10.mbn`, `ornnv10.bin` (NVM), version `BTFW.ORNE.1.0.0-00178-PATCHZ-1.121929.3.177727.3_DEF` (`refs/phone-current/bluetooth/`) | Existing parts are WCN6750 and Peach — WCN7750 needs its own bring-up (BT init via `bluetooth { rampatch; nvm; }` data is now available) |
| Audio | **Active in live DT**: WCD939x codec (`status = "okay"`, runtime `3-000e wcd939x-i2c`), LPASS macros, sound card `tuna-qrd-snd-card`, two **TFA98xx** amps on `i2c@a94000` at 0x34 / 0x35 (no status → enabled; reset GPIO 2 and 69; Android boot log: `TFA986x detected` at both `5-0034` and `5-0035`), mic codec reset GPIO 150 (`msm_cdc_pinctrl@32` → `wcd_reset_active`), ACDB calibration `etc/acdbdata/tuna_qrd/QRD_tuna_acdb_cal.acdb` (3,167,610 B). **Disabled in DT**: WCD9378 codec, WSA884x ×2 and `wsa-macro@6B00000` (SoundWire path) | Not AW88261 / WCD938x: audio needs new work, incl. TFA98xx amps |
| Cameras | From vendor `lib64/camera/*arbok*`: **wide = OmniVision OV50H** (`arbok_wide_p24c256f_ov50h`), **front = Samsung S5KJN1** (`arbok_front_p24c128g_s5kjn1`), **ultra-wide = Samsung S5KJN1** (`arbok_ultrawide_p24c128g_s5kjn1`), **telephoto = Samsung S5KJN5** (`arbok_tele_p24c256f_s5kjn5`). Camera ICP firmware `CAMERA_ICP.*` in `vendor/firmware`. Android boot log 2026-12-16 confirms all four: `arbok_qtech_ov50h_main` slot 0 addr `0x6c` id `0x5046`; `arbok_qtech_s5kjn1_uw` slot 2 addr `0x5a` id `0x38e1`; `arbok_sunny_s5kjn5_tele` slot 3 addr `0x20` id `0x38e5`; `arbok_qtech_s5kjn1_front` slot 1 addr `0x7a` id `0x38e1` | ios-hyper's `camera-sm8850`/`camera-sm7325` parts are for other sensors/ISP wiring — new port needed |
| Fingerprint | `goodix,fingerprint` | Not needed for Darwin |
| Haptics config | `etc/Hapticsconfig.xml` + `etc/HapticsPolicy.xml` in vendor | with the Awinic AW869x part above |
| PMICs (SPMI bus 0) | **Enabled in live DT**: PMK8550@0 (PON `pon_hlos@1300`, RTC `rtc@6100`), PMXR2230@1 (GPIO6 = volume up, flash LED, UFS/TS supplies), PM8550VS_D@3, PM8550VE_F@5, PM8550VS_G@6 (BT reset GPIO4), PMIH010x@7 (hv-haptics, eusb2 repeater), PMR735D@a. **Declared but `status = "disabled"`**: PM8550VS C/E/F/J, PM8550VE D/G/I, PM8010 M/N, PMD802X; SPMI bus 1 (`cnfg 0x0c432000`) disabled | live DT `spmi0_bus`; `buttons-pmic`, `rtc` and candidate `torch-pm8350c` are data |
| Charger / gauge | `qcom,pmic_glink` (ADSP charger PD) → `battery_charger: qcom,battery_charger` (`compatible = "qcom,battery-charger"`; Nothing props `qcom,ship-mode-immediate`, `nt_low-power-off-soc0-vbat = <0xc80>` = 3200 mV) + `pmic_glink_log` nodes `qcom,battery-debug`, `qcom,charger-ulog-glink`; no discrete SMB/charger IC node in live DT | Battery via UEFI charger protocols later |
| Modem / DSPs | Firmware images: `modem.img` (173 MB), `dsp.img` (67 MB), `bluetooth.img` (372,736 B), plus reserved regions from live DT: `mpss_mem` 0x88100000 +0xcd00000, `wpss_mem` 0x97000000 +0x1900000, `cdsp_mem` 0x98900000 +0x1400000, `adspslpi_mem` 0x99e00000 +0x5a80000, `wlan_msa_mem` 0xa6400000 +0xc00000. WLAN firmware blobs are not in the vendor image (configs only) | Modem/DSP bring-up is phone-specific (`modem-sm8850` cannot be assumed) |
| GPU | Adreno 825 (`qcom,gpu-model = "Adreno825"`; runtime sysfs `gpu_model` = `Adreno825`, available frequencies 1150/1100/1050/937/873/763/688/644/510/362/264 MHz). **Vendor GPU firmware present**: `gen80000_gmu.bin`, `gen80000_sqe.fw`, `gen80000_aqe.fw`, `gen80000_zap.mbn` (plus `gen80600_gmu.bin`, `gen70900/70e00_zap.mbn` for other chips) in `vendor/firmware` | `boards.py status metroid` lists `gpu-gen8` as listable (no `adreno { }` data needed), but `adreno_gen8.c` today targets Adreno 840v2 (chip `0x44050a01`, GMU `0x8020100`, firmware `gen80200_*`) and 830 (`0x44050001`); the 825's chip ID, GMU message block and speed bins are **unconfirmed** and it must not be assumed to work |
| Sensors | Vendor `etc/sensors/config/` QRD files (`hw_platform: QRD`): **`pakala_qrd_icm4x6xx_0.json`** (IMU, TDK InvenSense ICM-4x6xx), **`pakala_qrd_mmc56x3x_0.json`** (magnetometer, MEMSIC MMC56x3x), **`pakala_qrd_tmd3765_0.json`** (ambient light / proximity, ams TMD3765); `pakala_qrd_default_sensors.json` maps the default Android sensors to `icm4x6xx`; `etc/sensors/hals.conf`: `sensors.qsh.so` + `sensors.dynamic_sensor_hal.so` | ios-hyper has `imu-lsm6dso` / `imu-bmi160` only: ICM-4x6xx is a new chip for the IMU driver (LSM6DSO appears only in `pakala_default_sensors.json` / `pakala_mtp_*`, the reference MTP board, not retail QRD) |

## Boot / partition layout (from the stock images and community trees)

| Item | Value | Source |
| --- | --- | --- |
| A/B slots + dynamic partitions | `AB_OTA_UPDATER := true`, super partition, group `qualcomm_dynamic_partitions` | LineageOS `BoardConfig.mk` |
| Boot header | version 4 (`BOOT_HEADER_VERSION=4`); vendor_boot v4 (`page_size 4096`, header 2128) | stock images; LineageOS tree |
| vendor_boot cmdline | `video=vfb:640x400,bpp=32,memsize=3072000 qcom_geni_serial.con_enabled=0 nosoftlockup console=ttynull ... log_buf_len=1M ignore_loglevel printk.devkmsg=on bootconfig` | stock `vendor_boot.img` |
| Bootconfig | `androidboot.hardware=qcom memcg=1 usbcontroller=a600000.dwc3 load_modules_parallel=true hypervisor.protected_vm.supported=true vendor.qspa=true serialconsole=0` | stock `vendor_boot.img` |
| Stock kernel cmdline / base (LineageOS) | `BOARD_KERNEL_BASE := 0x00000000`, pagesize 4096, offsets 0x8000 / 0x01000000 / 0x0100, `BOARD_DTB_OFFSET := 0x01f00000` (vendor_boot dtb_addr is `0x01f00000` — matches); older recovery tree said `0x3fff8000` | LineageOS tree; stock `vendor_boot.img` |
| Kernel modules | **341** `.ko` modules in the vendor ramdisk (`vendor_boot_a`, LZ4-compressed cpio) | verified by extracting `vendor_boot_a`; matches the LineageOS `BoardConfig.mk` comment |
| USB controller | `a600000.dwc3` | stock bootconfig |
| `fastboot getvar` (locked, 2026-12-16) | `product: sun`, `unlocked: no`, `current-slot: a`, `slot-count: 2`, `secure: yes`, `variant: SM8 UFS`, `is-userspace: no`, `max-download-size: 805306368` | fastboot on the phone |
| `uefi` partition | `partition-type:uefi: raw`, `partition-size:uefi: 0x500000` (5,242,880 B) | fastboot getvar |

## To confirm from the phone

- [x] Live FDT (`/sys/firmware/fdt`) vs the offline merged tree — pulled 2026-12-16, same compare result
- [x] `/proc/cmdline`: `msm_drm.dsi_display0=qcom,mdss_dsi_rm692j0_120hz_fhd_plus_dsc_cmd` — panel confirmed
- [x] `ro.boot.dtbo_idx=145` — overlay 145 confirmed
- [x] `fastboot getvar` (2026-12-16, locked): `product: sun`, `unlocked: no`, `current-slot: a`, `slot-count: 2`, `secure: yes`, `variant: SM8 UFS`, `is-userspace: no`, `partition-type:uefi: raw`, `partition-size:uefi: 0x500000`
- [ ] Bootloader unlock (`ro.boot.flash.locked=1`, `unlocked: no`)
- [x] Current-built slot a dump (2026-12-16, all nine): `boot_a`, `dtbo_a`, `uefi_a`, `vendor_boot_a`,
      `init_boot_a`, `vbmeta_a`, `xbl_a`, `abl_a`, `bluetooth_a` analysed (`docs/uefi.md`,
      `refs/phone-current/`); BT firmware files `ornbtfw10.{tlv,mbn,ver}` + `ornnv10.bin` extracted
- [x] Current `nt_uefi`/`nt_kmsg`/`uefivarstore` pulled from the phone with temp root (2026-12-16, kept in `refs/phone-live/`, never committed): latest `Final RAM Partitions` equals the Dec 5 list; `Sec.efi` at `0xA7001000`; `DxeCore.efi` ~`0xD73CD000`; kernel sees `splash_region` `0xfc800000..0xff2fffff` (44,032 KiB) and drives 1260×2800 at 120/90 fps; UFS ICE v4.0.3 / MCQ 9 queues; PMIC arbiter v7 (`0x70020000`); touch FocalTech V4.2 (`fts_ts`, SPI `a90000`, firmware `/vendor/firmware/focaltech_ts_fw_boe.bin` 147,456 B, IRQ/reset TLMM 176/189); all four cameras probe successfully; TFA986x ×2, Adreno825, WCN7750/icnss2, `gsi_tool` present and `gsi_tool status` → `normal`, `com.android.dynsystem` installed; temp root was KernelSU (`/system/bin/su`), lost after the fastboot reboot until re-rooted
- [x] PMIC slave map, PON/RTC, flash LED module, WCD939x/TFA98xx audio nodes, WCN7750 pins: read from the live DT
      (see Parts table). Haptic chip Awinic **AW86938** (UEFI log); Android driver confirms `haptic_hv` and `aw9380x_cap`
- [x] PMIC arbiter version register on hardware: v7, `0x70020000` (kernel boot log 2026-12-16)
- [ ] Flash LED / torch verified on hardware with `torch { flash = <0x1ee>; alarm = <0x10a>; }`
- [ ] Exact touch controller part number (FocalTech FTS family; firmware `focaltech_ts_fw_boe.bin` in vendor) and
      remaining SPI wiring keys
- [ ] WLAN firmware blobs from the phone's firmware partitions (`firmware_mnt` is empty in `vendor.img`; BT patch/NVM
      already extracted from `bluetooth_a`)
- [ ] Modem, DSP, IPA, fastrpc, WLAN (WPSS) block addresses from the live tree
- [ ] GPU chip ID, speed bins, GMU message block; whether `gen80000_*` firmware works with `adreno_gen8.c`
- [x] `gsi_tool` availability on Nothing OS 5.0: `/system/bin/gsi_tool` present, `gsi_tool status` → `normal`, `com.android.dynsystem` installed (DSU path available for the persistent install)

## DSU path (2026-12-16) — go

Checked with temp root on `C5.0-261127-1550`:

- `/system/bin/gsi_tool` exists; `gsi_tool status` prints `normal`.
- package `com.android.dynsystem` is installed.

**Go** for the DSU path (installing/removing a GSI not exercised yet) — this is the expected
host for the persistent iOS install in G7.

## Sources

- `NothingOSS/android_kernel_msm-6.6_nothing_sm8735` (GPL-2.0), branch `sm8735/v/mr`
- Nothing OS 5.0 images `Metroid_C5.0-260924-2115`: Nothing Archive release (`image-boot.7z`,
  `image-firmware.7z`, append-only hash list) and the full OTA zip (sha256 `1db1ae79…f9724b`); the
  extracted `vendor` EROFS tree (5.0 GB) and `odm` tree (2.1 MB) were inspected for camera, sensor,
  WLAN firmware and audio calibration files
- `logix727/android_device_nothing_metroid`, `SavedByLight/android_device_nothing_metroid` (community, reference only)
- `Project-Silicium/Mu-Silicium`; `melvincarroz/ios-hyper` (reference port for popsicle / SM8850)
