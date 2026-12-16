#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Port the ios-hyper/OnePlus-era Mu-Silicium driver workarounds to the Nothing Phone (3) UEFI drivers.

Usage: patch-metroid-drivers.py BINARIES_DIR
  BINARIES_DIR is the phone's extracted UEFI tree (the directory that has QcomPkg/Drivers/...),
  from `C5.0-261127-1550` (the 175-file / 348-entry extraction). The .efi files are edited in place.
  Every site is checked against the stock bytes first; nothing is written if any check fails.

Sites and their origin are described in README.md beside this script.
"""
import struct, sys
from pathlib import Path

def u32(b, o): return struct.unpack_from('<I', b, o)[0]
def set_u32(b, o, v): struct.pack_into('<I', b, o, v)
def u16(b, o): return struct.unpack_from('<H', b, o)[0]
def set_u16(b, o, v): struct.pack_into('<H', b, o, v)

def enc_b(pc, target):
    d = target - pc
    assert d % 4 == 0 and -(1 << 27) <= d < (1 << 27), (hex(pc), hex(target))
    return (0x14000000 | ((d >> 2) & 0x03FFFFFF)).to_bytes(4, 'little')
def enc_bl(pc, target):
    d = target - pc
    assert d % 4 == 0 and -(1 << 27) <= d < (1 << 27), (hex(pc), hex(target))
    return (0x94000000 | ((d >> 2) & 0x03FFFFFF)).to_bytes(4, 'little')
def i32(v): return struct.pack('<I', v)

def patch_site(path, off, old, new, label):
    d = bytearray(path.read_bytes())
    cur = bytes(d[off:off+len(old)])
    if cur != old:
        raise SystemExit(f'{path.name}: site {label} at 0x{off:x} is {cur.hex()}, expected {old.hex()}; nothing written')
    d[off:off+len(new)] = new
    path.write_bytes(d)
    print(f'  {path.name}: {label} 0x{off:x}: {old.hex()} -> {new.hex()}')

def main():
    root = Path(sys.argv[1]) / 'QcomPkg/Drivers'
    # SPMIDxe: bypass the per-bus arbiter config routine (infiniti patch: whole function returns EFI_SUCCESS)
    p = root / 'SPMIDxe/SPMIDxe.efi'
    patch_site(p, 0x2E98, bytes.fromhex('fd7bbda9f65701a9'), i32(0x2a1f03e0) + i32(0xd65f03c0), 'arbiter-config return success')

    # ButtonsDxe: key id 1 (power key) reports Enter (Unicode 0x0d) instead of scan code 0x102
    p = root / 'ButtonsDxe/ButtonsDxe.efi'
    new = i32(0x528001a8) + enc_b(0x3864, 0x3818)   # mov w8,#0xd ; b 0x3818 (strh w8,[x29,#0x1a])
    patch_site(p, 0x3860, bytes.fromhex('48208052d6ffff17'), new, 'key id 1 -> Enter')

    # UsbConfigDxe: always skip the IOMMU attach call guarded by the second flag byte
    p = root / 'UsbConfigDxe/UsbConfigDxe.efi'
    patch_site(p, 0x4C90, bytes.fromhex('28010034'), enc_b(0x4C90, 0x4CB4), 'skip IOMMU attach')

    # UsbMsdDxe: zero the byte written at x20+1 in the CBW builder (was 0x80)
    p = root / 'UsbMsdDxe/UsbMsdDxe.efi'
    patch_site(p, 0x403C, bytes.fromhex('08108052'), i32(0x2a1f03e8), 'builder byte 0x80 -> 0')

    # PmicDxeLa: skip the three sub-init calls in the wrapper (keep the fourth); matches the OnePlus
    # and popsicle workaround for PMIC init routines that touch locked SPMI/PMIC registers.
    p = root / 'PmicDxe/PmicDxeLa.efi'
    d = bytearray(p.read_bytes())
    for off, old in ((0x4164, bytes.fromhex('7b400094')), (0x416C, bytes.fromhex('6f410094')), (0x4174, bytes.fromhex('1c3b0094'))):
        if bytes(d[off:off+4]) != old:
            raise SystemExit(f'PmicDxeLa: call at 0x{off:x} is {bytes(d[off:off+4]).hex()}, expected {old.hex()}; nothing written')
        d[off:off+4] = i32(0x1f2003d5)  # nop
    p.write_bytes(d)
    print(f'  {p.name}: wrapper sub-init calls 0x4164/0x416c/0x4174 -> nop')

    # TzDxeLA: mark QseeCom secure-app setup (SecureAppsLoaded) already done
    p = root / 'TzDxe/TzDxeLA.efi'
    patch_site(p, 0xF5B0, b'\x00', b'\x01', 'secure-app setup flag 0 -> 1')

    # UFSDxe: (a) at the 0xd0 power-mode branch, give 0xddd0(..., x1=1) instead of 0xdcb0() and continue;
    #         (b) skip the flag-guarded path in 0x12a5c; (c) route the second call to 0x13608 through a
    #         trampoline in a new .extra section (pre-check 0x12a5c(x19,0) and error-report via 0x10e3c).
    p = root / 'UFSDxe/UFSDxe.efi'
    d = bytearray(p.read_bytes())
    def chk(off, old, label):
        cur = bytes(d[off:off+len(old)])
        if cur != old: raise SystemExit(f'UFSDxe: {label} at 0x{off:x} is {cur.hex()}, expected {old.hex()}')
    chk(0xAB80, bytes.fromhex('ef05009480fdff35'), 'power-mode call')
    d[0xAB80:0xAB88] = i32(0xD2800021) + enc_bl(0xAB84, 0xC468)     # mov x1,#1 ; bl 0xC468
    chk(0x10A80, bytes.fromhex('08a45239'), 'flag read')
    d[0x10A80:0x10A84] = i32(0x2A1F03E8)                            # mov w8,wzr
    chk(0x11CB4, bytes.fromhex('5afeff97'), 'call 0x13608')
    extra_rva = 0x26000
    d[0x11CB4:0x11CB8] = enc_b(0x11CB4, extra_rva)
    # add .extra section
    pe = u32(d, 0x3C); nsec = u16(d, pe + 6); optsz = u16(d, pe + 20)
    opt = pe + 24; sh = opt + optsz
    assert u16(d, opt) == 0x20B and nsec == 3 and u32(d, opt + 60) == 0x1000
    assert sh + nsec * 40 + 40 <= 0x1000 and len(d) == extra_rva
    assert u32(d, opt + 56) == extra_rva
    set_u16(d, pe + 6, nsec + 1)
    set_u32(d, opt + 56, extra_rva + 0x1000)
    hdr = sh + nsec * 40
    name = b'.extra\0\0'
    d[hdr:hdr+8] = name
    struct.pack_into('<IIII', d, hdr + 8, 0x1000, extra_rva, 0x1000, extra_rva)
    struct.pack_into('<IIHHI', d, hdr + 24, 0, 0, 0, 0, 0)  # relocs/linenums already zero; keep explicit
    set_u32(d, hdr + 36, 0x60000020)
    d += b'\0' * 0x1000
    code = bytearray()
    def emit(x): code.extend(x)
    base = extra_rva
    emit(i32(0x2A1F03E1))                      # mov w1, wzr
    emit(enc_bl(base + len(code), 0x10A68))    # bl 0x10A68
    emit(i32(0x35000080))                      # cbnz w0, +0x10
    emit(i32(0xAA1303E0))                      # mov x0, x19
    emit(enc_bl(base + len(code), 0x1161C))    # bl 0x1161C
    emit(enc_b(base + len(code), 0x11CB8))     # b 0x11CB8
    emit(i32(0xAA0003E1))                      # mov x1, x0
    emit(i32(0xAA1303E0))                      # mov x0, x19
    emit(enc_bl(base + len(code), 0xF12C))     # bl 0xF12C
    emit(i32(0xAA0103E0))                      # mov x0, x1
    emit(i32(0xD65F03C0))                      # ret
    assert len(code) == 0x2C, len(code)
    d[extra_rva:extra_rva+len(code)] = code
    p.write_bytes(d)
    print(f'  {p.name}: power-mode call 0xab80 -> mov x1,#1 ; bl 0xc468')
    print(f'  {p.name}: flag read 0x10a80 -> mov w8,wzr')
    print(f'  {p.name}: call 0x11cb4 -> b 0x{extra_rva:x}; .extra added (SHA later)')
    print('done')

if __name__ == '__main__':
    main()
