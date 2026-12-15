#!/usr/bin/env bash
# package-release.sh OUT_DIR: pack the device package reproducibly, with SHA256SUMS.
# The archive holds only what this repository owns: same commit + same tag -> same bytes.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
OUT=${1:-dist}
VERSION=${VERSION:-$(git describe --tags --always --dirty 2>/dev/null || echo snapshot)}
NAME=ios-nothing-metroid-$VERSION

rm -rf "$OUT"
mkdir -p "$OUT/$NAME"

# tracked files only (falls back to the working tree outside git)
if git rev-parse --git-dir > /dev/null 2>&1 && [ -n "$(git ls-files)" ]; then
	git ls-files -z | while IFS= read -r -d '' f; do
		case "$f" in images/*) continue ;; esac
		mkdir -p "$OUT/$NAME/$(dirname "$f")"
		cp "$f" "$OUT/$NAME/$f"
		chmod 0644 "$OUT/$NAME/$f"
	done
else
	for f in LICENSE NOTICE.md CONTRIBUTING.md README.md BUILDING.md board.dts soc.dtsi .gitignore; do
		[ -f "$f" ] || continue
		mkdir -p "$OUT/$NAME/$(dirname "$f")"
		cp "$f" "$OUT/$NAME/$f"
		chmod 0644 "$OUT/$NAME/$f"
	done
	for d in docs scripts .github; do
		[ -d "$d" ] && cp -R "$d" "$OUT/$NAME/$d"
	done
fi

# deterministic archive: sorted names, fixed mtime/owner, gzip without timestamp
( cd "$OUT" && tar --sort=name --mtime='UTC 1970-01-01' --owner=0 --group=0 --numeric-owner \
	-cf - "$NAME" | gzip -9 -n > "$NAME.tar.gz" )
( cd "$OUT" && rm -rf "$NAME" && sha256sum "$NAME.tar.gz" > SHA256SUMS )
cat "$OUT/SHA256SUMS"
