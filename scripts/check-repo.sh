#!/usr/bin/env bash
# check-repo.sh: repository hygiene and package sanity, run on every push and locally.
#   ./scripts/check-repo.sh            hygiene + package sanity
#   HAKIOS_DIR=../ios-hyper ./scripts/check-repo.sh   also run the kernel's package checks
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

fail=0
bad() { echo "check-repo: $*" >&2; fail=1; }

# --- nothing proprietary, no build output, no dumps --------------------------------------------
forbidden=$(find . -path ./.git -prune -o \( \
	-name '*.dtb' -o -name '*.dtbo' -o -name 'phone.dts' -o -name '*.ipsw' -o -name '*.im4p' \
	-o -name '*.apfs' -o -name '*.dmg' -o -name 'DeviceTree*.bin' -o -name 'identity.bin' \
	-o -name '*.zip' -o -name '*.img' -o -name '*.elf' -o -name '*.mbn' -o -name '*.tlv' \) -print)
[ -z "$forbidden" ] || bad "proprietary or binary files are not committed: $forbidden"
for dir in firmware build dts-android; do
	[ ! -e "$dir" ] || bad "directory $dir/ must never be committed"
done

# nothing suspiciously large (firmware/images sneak in as other extensions)
big=$(find . -path ./.git -prune -o -type f -size +2M -print)
[ -z "$big" ] || bad "files over 2 MB are not expected in this repository: $big"

# --- the package agrees with itself ------------------------------------------------------------
grep -q 'name = "metroid"' board.dts || bad 'board.dts: name = "metroid" not found'
grep -q 'soc = "sm8735"' board.dts || bad 'board.dts: soc = "sm8735" not found'
grep -q 'name = "sm8735"' soc.dtsi || bad 'soc.dtsi: name = "sm8735" not found'

# --- files the project expects -----------------------------------------------------------------
for f in README.md BUILDING.md NOTICE.md CONTRIBUTING.md LICENSE docs/plan.md docs/hardware.md \
	docs/offline-prep.md docs/uefi.md board.dts soc.dtsi .gitignore; do
	[ -f "$f" ] || bad "missing $f"
done

# --- the kernel's own checks, when a checkout is given -----------------------------------------
if [ -n "${HAKIOS_DIR:-}" ]; then
	[ -x "$HAKIOS_DIR/tools/device.py" ] || [ -f "$HAKIOS_DIR/tools/device.py" ] || { echo "check-repo: HAKIOS_DIR=$HAKIOS_DIR has no tools/device.py" >&2; exit 2; }
	here=$(pwd)
	if [ -d "$HAKIOS_DIR/arch/arm64/boot/dts/metroid" ]; then
		# already present (brought in earlier, or a work copy): hold the checkout to this repository's files
		cp board.dts soc.dtsi "$HAKIOS_DIR/arch/arm64/boot/dts/metroid/"
	else
		python3 "$HAKIOS_DIR/tools/device.py" add --from "$here" > /dev/null
	fi
	python3 "$HAKIOS_DIR/tools/boards.py" check
	python3 "$HAKIOS_DIR/tools/boards.py" status metroid | head -20
fi

if [ "$fail" -ne 0 ]; then exit 1; fi
echo "check-repo: ok"
