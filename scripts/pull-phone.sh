#!/usr/bin/env bash
# pull-phone.sh OUT [--partitions]: read-only pull of what the port needs from the Nothing Phone (3)
# (metroid) while it runs Nothing OS.
#
# Phone: booted in Nothing OS, USB debugging on, this computer allowed, and temp root granted to
# "Shell" in the root manager. Nothing is written to the phone: every command is a cat / getprop.
#
# What it copies (your phone's own files: keep them on the computer, never commit them):
#   fdt-live.dtb      /sys/firmware/fdt: the live device tree (base + applied overlays + fixups)
#   cmdline-live.txt  /proc/cmdline (active panel name, dtbo index, boot args)
#   props.txt         the phone's build and boot properties
#   partitions/*.img  only with --partitions: the small slot partitions (dtbo, vendor_boot, boot,
#                     init_boot, vbmeta, uefi, xbl, abl) + bluetooth, each read whole and checked
#   SHA256SUMS        of everything copied
set -euo pipefail
die() { echo "pull-phone: $*" >&2; exit 1; }
OUT=${1:?usage: scripts/pull-phone.sh OUT [--partitions]}
[ "${2:-}" = "--partitions" ] || [ -z "${2:-}" ] || die "unknown option ${2}: only --partitions is known"
WANT_PARTITIONS=0
[ "${2:-}" = "--partitions" ] && WANT_PARTITIONS=1

command -v adb > /dev/null || die "no adb (Android platform-tools)"
adb_() { adb "$@" 2> /dev/null | tr -d '\r'; }
adbs() { adb_ shell "$@"; }

[ "$(adb get-state 2> /dev/null | tr -d '\r' || true)" = device ] ||
	die "no phone on adb (Nothing OS running, USB debugging on, this computer allowed?)"

dev=$(adbs getprop ro.product.device)
dev_v=$(adbs getprop ro.product.vendor.device)
model=$(adbs getprop ro.product.model)
board=$(adbs getprop ro.product.board)
case "$(printf '%s %s %s\n' "$dev" "$dev_v" "$model" | tr 'A-Z' 'a-z')" in
*metroid* | *a024*) ;;
*) die "this is not a Nothing Phone (3) (metroid): device='$dev' vendor.device='$dev_v' model='$model' board='$board'" ;;
esac

uid=$(adb exec-out su -c id 2> /dev/null | tr -d '\r' || true)
case "$uid" in
uid=0*) ;;
*) die "no root for the adb shell (got: ${uid:-nothing}). Grant \"Shell\" in the root manager (temp root), keep the phone awake and run again" ;;
esac
echo "phone: $model ($dev, board $board), root: ${uid%% *}"

mkdir -p "$OUT/partitions"
OUT=$(cd "$OUT" && pwd)

# --- live FDT -----------------------------------------------------------------------------------
echo "  fdt-live.dtb"
adb exec-out su -c 'cat /sys/firmware/fdt' > "$OUT/fdt-live.dtb" ||
	die "could not read /sys/firmware/fdt as root"
[ -s "$OUT/fdt-live.dtb" ] || die "fdt-live.dtb is empty"
if command -v xxd > /dev/null; then
	magic=$(xxd -p -l 4 "$OUT/fdt-live.dtb")
else
	magic=$(od -An -tx1 -N4 "$OUT/fdt-live.dtb" | tr -d ' \n')
fi
[ "$magic" = "d00dfeed" ] || die "fdt-live.dtb: not a flattened device tree (magic $magic)"

# --- cmdline and properties (plain reads) --------------------------------------------------------
echo "  cmdline-live.txt"
adb exec-out su -c 'cat /proc/cmdline' > "$OUT/cmdline-live.txt" || die "could not read /proc/cmdline"
echo "  props.txt"
{
	for p in ro.product.device ro.product.vendor.device ro.product.model ro.product.board \
		ro.build.display.id ro.build.version.release ro.build.version.incremental ro.build.fingerprint \
		ro.vendor.build.fingerprint ro.boot.slot_suffix ro.boot.boot_devices ro.boot.hardware \
		ro.boot.dtbo_idx ro.boot.product.hardware.sku ro.boot.verifiedbootstate ro.boot.flash.locked; do
		printf '%s=%s\n' "$p" "$(adbs getprop "$p")"
	done
} > "$OUT/props.txt"

# --- optional: the small slot partitions, read whole and compared with blockdev -----------------
if [ "$WANT_PARTITIONS" = 1 ]; then
	slot=$(sed -n 's/^ro\.boot\.slot_suffix=//p' "$OUT/props.txt")
	names="dtbo vendor_boot boot init_boot vbmeta uefi xbl abl"
	for base in $names; do
		p=$base$slot
		[ -e "/dev/block/by-name/$p" ] || { echo "  $p: not on this phone, skipped"; continue; }
		want=$(adb exec-out su -c "blockdev --getsize64 /dev/block/by-name/$p" | tr -d '\r' | head -n 1)
		case "$want" in ''|*[!0-9]*) die "$p: no size from blockdev ('$want')" ;; esac
		echo "  partitions/$p.img ($want bytes)"
		adb exec-out su -c "cat /dev/block/by-name/$p" > "$OUT/partitions/$p.img" ||
			die "$p: read failed"
		got=$(wc -c < "$OUT/partitions/$p.img" | tr -d ' ')
		[ "$got" = "$want" ] || die "$p: copied $got of $want bytes"
	done
	for p in bluetooth; do
		[ -e "/dev/block/by-name/$p" ] || { echo "  $p: not on this phone, skipped"; continue; }
		want=$(adb exec-out su -c "blockdev --getsize64 /dev/block/by-name/$p" | tr -d '\r' | head -n 1)
		case "$want" in ''|*[!0-9]*) die "$p: no size from blockdev ('$want')" ;; esac
		echo "  partitions/$p.img ($want bytes)"
		adb exec-out su -c "cat /dev/block/by-name/$p" > "$OUT/partitions/$p.img" || die "$p: read failed"
		got=$(wc -c < "$OUT/partitions/$p.img" | tr -d ' ')
		[ "$got" = "$want" ] || die "$p: copied $got of $want bytes"
	done
fi

( cd "$OUT" && find . -type f ! -name SHA256SUMS -exec shasum -a 256 {} + | sort -k 2 > SHA256SUMS )
echo "pull-phone: done -> $OUT"
ls -la "$OUT"
