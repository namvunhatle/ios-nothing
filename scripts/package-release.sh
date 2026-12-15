#!/usr/bin/env bash
# package-release.sh OUT_DIR: pack the device package reproducibly, with SHA256SUMS.
# The archive holds only what this repository owns: same commit + same tag -> same bytes.
# Portable: works with GNU or BSD userlands (Python builds the tar and hashes).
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

# deterministic archive: sorted names, fixed mtime/owner/mode, gzip without timestamp
python3 - "$OUT" "$NAME" <<'PY'
import gzip, hashlib, io, os, sys, tarfile
out, name = sys.argv[1], sys.argv[2]
root = os.path.join(out, name)
files = []
for d, _, fs in os.walk(root):
    for f in fs:
        p = os.path.join(d, f)
        files.append((os.path.relpath(p, out).replace(os.sep, '/'), p))
files.sort()
raw = io.BytesIO()
with tarfile.open(fileobj=raw, mode='w', format=tarfile.PAX_FORMAT) as tar:
    for rel, p in files:
        info = tarfile.TarInfo(rel)
        data = open(p, 'rb').read()
        info.size = len(data)
        info.mtime = 0
        info.mode = 0o644
        info.uid = info.gid = 0
        info.uname = info.gname = ''
        tar.addfile(info, io.BytesIO(data))
archive = os.path.join(out, name + '.tar.gz')
with open(archive, 'wb') as f:
    # mtime=0: no gzip timestamp; fixed compresslevel
    with gzip.GzipFile(filename='', mode='wb', fileobj=f, mtime=0, compresslevel=9) as gz:
        gz.write(raw.getvalue())
digest = hashlib.sha256(open(archive, 'rb').read()).hexdigest()
with open(os.path.join(out, 'SHA256SUMS'), 'w') as f:
    f.write(f'{digest}  {name}.tar.gz\n')
print(f'{digest}  {name}.tar.gz')
PY
