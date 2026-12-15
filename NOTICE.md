# Credits and notices

ios-nothing is an unofficial, experimental port of iOS 27 (Darwin 27) to the
**Nothing Phone (3)** (codename `metroid`, Qualcomm SM8735 / Snapdragon 8s Gen 4),
running next to Nothing OS. It builds on the work of these projects and people:

| Project | What it gives this port | Licence / terms |
| --- | --- | --- |
| [ios-hyper](https://github.com/melvincarroz/ios-hyper) by Melvin Carroz and contributors | The Xiaomi 17 Pro Max port: build pipeline, boot image tools, UEFI package pattern, phone scripts, and the documentation this port follows | MIT for the port's own work; APSL 2.0 for what extends Apple's kernel and came from HakiOS |
| HakiOS | XNU kernel with the Darwin-on-Qualcomm platform layer, loader, drivers, Darwin 26/27 user-land builders, host tests | MIT and APSL 2.0 (see ios-hyper's `LICENSE`/`NOTICE.md`) |
| [Project Silicium / Mu-Silicium](https://github.com/Project-Silicium/Mu-Silicium) | EDK2-based UEFI for Qualcomm phones, the base of every UEFI port here | see upstream |
| [Apple XNU](https://github.com/apple-oss-distributions/xnu) and iOS | The kernel source and the OS images used to build Darwin; nothing of Apple's is redistributed here | APSL 2.0 / Apple's terms |
| [NothingOSS](https://github.com/NothingOSS) kernel source (`android_kernel_msm-6.6_nothing_sm8735`) | The GPL kernel and device-tree sources for the Nothing Phone (3) used as hardware reference | GPL-2.0 |
| [Nothing Archive](https://github.com/spike0en/nothing_archive) | Index of Nothing OS firmware and full OTA packages, used to obtain the stock firmware for offline analysis | archive of Nothing's own files |
| LineageOS 23 device trees for `metroid` (community) | Cross-reference for the phone's partition layout and hardware | Apache-2.0 / GPL |

Other components fetched by the upstream build (theos, Mesa Turnip, zink,
FFmpeg, procursus, and others) are credited in ios-hyper's `NOTICE.md` and
`external/README.md`.

Nothing of Apple's, Nothing's, Qualcomm's or XIAOMI's is in this repository.
No firmware, device tree dump, IPSW or signing identity is committed here.
