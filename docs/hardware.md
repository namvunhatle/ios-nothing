# Hardware profile — Nothing Phone (3) (`metroid`)

Everything here is either **verified from a named source** or explicitly marked **to confirm on the
phone**. Values that come from the phone's own live device tree or firmware are filled in as they are
extracted.

## Identity

| Field | Value | Source |
| --- | --- | --- |
| Model | Nothing Phone (3) | — |
| Device codename | `metroid` | Nothing Archive, LineageOS device trees, community repos |
| Board name | `arbok` | LineageOS `build_tuna_dtb.sh` comments ("arbok is Nothing's board name"); kernel source `tuna-arbok-common-overlay.dtsi` |
| SoC | SM8735 (Snapdragon 8s Gen 4) | `NothingOSS/android_kernel_msm-6.6_nothing_sm8735` repo description |
| Platform / DTS family | `tuna` (SM8735 family), clock headers use `sun` names | kernel source `tuna.dtsi`, `tuna-*.dtsi`, `gcc-tuna.c` |
| GPU | Adreno 825 | LineageOS `BoardConfig.mk` (`TARGET_BOARD_PLATFORM_GPU := Adreno-825`) |
| Display | 2800 × 1260, 144 Hz, 460 dpi (recovery config); brightness node `panel0-backlight` | community recovery `BoardConfig.mk` (`SavedByLight/android_device_nothing_metroid`) |
| Target OS | Nothing OS 5.0 (`Metroid_C5.0-260924-2115`) on the development phone | owner's phone; Nothing Archive changelog |
| Kernel | GKI 6.6 (`NothingOSS/..._sm8735`, branch `sm8735/v/mr`) | kernel repo |

## SoC blocks (from the NothingOSS kernel source)

Read from `arch/arm64/boot/dts/vendor/qcom/tuna.dtsi`, `tuna-thermal.dtsi`,
`tuna-reserved-memory.dtsi`, `msm-arm-smmu-tuna.dtsi`, and `drivers/clk/qcom/{gcc,dispcc}-tuna.c`.
These are **candidate** values for `soc.dtsi`; they are held against the phone's live device tree by
`tools/boards.py compare metroid --dts phone.dts` before being relied on.

| Item | Value | Where in the source |
| --- | --- | --- |
| Interrupt controller (GICv3) | dist `0x17100000`, redist `0x17180000`, size `0x200000`, stride `0x40000` | `interrupt-controller@17100000` |
| CPU cores | 8, MPIDR `0x000 0x100 0x200 0x300 0x400 0x500 0x600 0x700` | `CPU0..CPU7` nodes, `reg` linear |
| Core shift | 8 | MPIDR numbering |
| Small cores | mask `0x7f` (7 cores at 1024 dmips, CPU7 at 1157) | `capacity-dmips-mhz` |
| CPU frequency block | EPSS, 4 domains at `0x17d91000`, `0x17d92000`, `0x17d93000`, `0x17d94000` | `qcom,cpufreq-hw` (`qcom,cpufreq-epss`) |
| GCC | `0x00100000` | `clock-controller@100000` (`qcom,tuna-gcc`) |
| `gcc-disp-ahb-cbcr` | `0x27004` | `gcc-tuna.c` (`gcc_disp_ahb_clk` kept always-on) |
| DISPCC | `0x0af00000` (size `0x20000`) | `clock-controller@af00000` (`qcom,tuna-dispcc`) |
| `dispcc-mdss-gdscr` | `0x9000` | `dispcc-tuna.c` `disp_cc_mdss_core_gdsc` |
| `dispcc-mdss-ahb-cbcr` | `0x80b0` | `dispcc-tuna.c` `disp_cc_mdss_ahb_clk` |
| Camera clock controller | `0x0ade0000` | `qcom,tuna-camcc` |
| GPU clock controller | `0x03d90000` | `qcom,tuna-gpucc` |
| Video / EVA clock controllers | `0x0aaf0000` / `0x0abf0000` | `qcom,tuna-videocc` / `qcom,tuna-evacc` |
| TCSR clock controller | `0x01fbf000` | `qcom,tuna-tcsrcc` |
| Pins (TLMM) | `0x0f100000` (node `0x0f000000` + `0x100000`; popsicle convention) | `pinctrl@f000000` / `qcom,tuna-tlmm` |
| PMIC arbiter (bus 0) | core `0x0c400000`, cnfg `0x0c42d000`, chnls `0x0c500000`, obsrvr `0x0c440000`, intr `0x0c4c0000` | `qcom,spmi@c42d000` |
| PMIC arbiter (bus 1) | cnfg `0x0c432000`, intr `0x0c4d0000` | `qcom,spmi@c432000` |
| Apps SMMU | `0x15000000` | `apps-smmu@15000000` |
| UFS host | `0x01d84000` (ufs_mem), ice `0x01d88000`, mcq_sqd `0x01da5000`, mcq_vs `0x01da4000` | `qcom,ufshc` |
| TSENS controllers (TM regs) | `0x0c228000`, `0x0c229000`, `0x0c22a000`, `0x0c22b000` (4 controllers; SROT `0x0c222000`..`0x0c225000`) | `tuna-thermal.dtsi` |
| RPMh apps RSC | `0x17a00000`, `tcs-offset 0xd00` | `apps_rsc: rsc@17a00000`, `drv@2` |
| RPMh command DB | `0x81c60000`, size `0x20000` | `aop_cmd_db_region@81c60000` |
| PSCI | `smc` (to confirm from the live `psci` node) | kernel source `psci` node |
| PMICs in the reference platform overlay | PMK8550, PMXR2230, PM8550VS, PMR735D, PM8550VE, PM8010, PMD802X (+ PM7550BA on `tuna-mtp-kiwi*`) | `tuna-pmic-overlay.dtsi`, `tuna-pm7550ba.dtsi` |

## Boot and partition layout (from community device trees)

| Item | Value | Source |
| --- | --- | --- |
| A/B slots + dynamic partitions | `AB_OTA_UPDATER := true`, super partition, group `qualcomm_dynamic_partitions` | recovery `BoardConfig.mk` |
| Boot image header | version 4 (`BOARD_BOOT_HEADER_VERSION := 4`) | LineageOS `BoardConfig.mk` |
| Kernel base / page size / dtb offset | `0x00000000` / 4096 / `0x01f00000` (LineageOS tree) vs `0x3fff8000` (older recovery tree) — confirm from stock boot image | LineageOS 23 device tree vs recovery tree |
| USB controller | `a600000.dwc3` (`androidboot.usbcontroller`) | `BOARD_BOOTCONFIG` |
| Kernel cmdline (stock-like) | `video=vfb:640x400,bpp=32,memsize=3072000 qcom_geni_serial.con_enabled=0 console=ttynull bootopt=64S3,32N2,64N2 erofs.reserved_pages=64 ...` | LineageOS `BoardConfig.mk` |
| Reference MTP touch node | STMicroelectronics FTS (`st,fts`) at I²C `0x49` on `qupv3_se4_i2c`, IRQ GPIO 176, reset GPIO 189 | kernel `tuna-mtp.dtsi` (reference design — **not yet confirmed for retail metroid**) |
| Glyph Matrix | 489-LED rear matrix (Nothing-specific, not in upstream kernel source) | public specs / Nothing OS |

## To confirm from firmware / the phone

- [ ] Retail `metroid` panel: DSI controller address, panel node name, brightness range/DCS command, command vs video mode
- [ ] Retail touch controller and wiring (Goodix GT9916 / FocalTech / ST FTS / other), serial engine, pins, supplies
- [ ] PMIC arbiter version (v7 vs v8 layout, `channel-map`), PMIC slave IDs for keys, RTC, flash LED, haptics
- [ ] Wi-Fi / Bluetooth combo chip and firmware (kernel modules, `kiwi` references)
- [ ] Modem / DSP firmware, IPA, fastrpc
- [ ] Audio codec, speaker amplifiers, ACDB graphs, microphones
- [ ] Cameras: sensors, CSI, ISP, clock/PLL configuration
- [ ] Haptics driver chip, sensors (IMU, light, proximity), charger/fuel gauge
- [ ] GPU: confirm Adreno 825 chip ID and whether upstream's gen8 driver covers it
- [ ] UEFI partition contents (drivers, memory map) and fastboot product name

## Sources

- `NothingOSS/android_kernel_msm-6.6_nothing_sm8735` (GPL-2.0), branch `sm8735/v/mr`
- Nothing OS 5.0 full OTA `Metroid_C5.0-260924-2115` (Nothing Archive index)
- `logix727/android_device_nothing_metroid` and `SavedByLight/android_device_nothing_metroid` (community, reference only)
- `Project-Silicium/Mu-Silicium` (platform layout, existing Nothing packages)
- `melvincarroz/ios-hyper` (reference port for popsicle / SM8850)
