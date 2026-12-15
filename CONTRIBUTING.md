# Contributing

Thanks for helping bring Darwin to the Nothing Phone (3) (`metroid`).

## Ground rules

- **No proprietary files, ever.** Do not commit Apple's files (IPSW contents,
  dyld caches, im4p, APFS images, identity files), Nothing's or Qualcomm's
  firmware, device-tree dumps (`*.dtb`, `*.dtbo`, `phone.dts`, `dts-android/`),
  or any signing key. `.gitignore` covers the usual names; `scripts/check-repo.sh`
  and CI reject them again.
- **No secrets, tokens, serial numbers or personal device identities.**
- **One topic per change**, and every task or bug gets an issue. Plans live in
  issues and milestones, not only in chat.
- Do not push directly to `main` once a change has been reviewed; open a pull
  request and let the checks run. Do not create tags, releases or force-push
  without the maintainer's agreement.

## Commits

Use [Conventional Commits](https://www.conventionalcommits.org/):

```
type(scope): summary
```

- `type`: `feat`, `fix`, `docs`, `ci`, `build`, `chore`, `refactor`, `test`
- `scope` (examples): `board`, `soc`, `uefi`, `kernel`, `drivers`, `scripts`,
  `repo`, `docs`

Examples:

```
feat(board): start metroid package from the phone's live device tree
docs(uefi): record what Mu-Silicium needs for SM8735
ci: run the kernel's package checks on push
```

The body explains **why**, and says where a value comes from when it is
hardware data (device-tree node, vendor kernel file, or a measurement).

## Checks before pushing

```sh
./scripts/check-repo.sh                     # repository hygiene + package sanity
# with a checkout of the kernel (ios-hyper) beside this repository:
python3 ../ios-hyper/tools/device.py add --from .
python3 ../ios-hyper/tools/boards.py check
python3 ../ios-hyper/tools/boards.py status metroid
```

CI runs the same checks against the kernel repository on every push.

## Where things live

| Path | Contents |
| --- | --- |
| `board.dts`, `soc.dtsi` | The HakiOS device package: what the phone has and where its SoC's blocks are |
| `docs/` | Hardware findings, porting plan, UEFI notes, environment notes |
| `scripts/` | Repository checks and release packaging |
| `images/` | Published boot images (only once something boots) |

`BUILDING.md` explains how this package is built into a boot image with the
kernel repository.
