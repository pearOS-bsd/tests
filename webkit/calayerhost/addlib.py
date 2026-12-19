#!/usr/bin/env python3
"""addlib.py IN OUT DYLIB: add an LC_LOAD_DYLIB command for DYLIB to the x86_64 slice of a (fat) Mach-O executable (dev copy only; the code signature is not touched, pearOS does not check it)."""
import struct, sys
src, dst, lib = sys.argv[1:4]
d = bytearray(open(src, 'rb').read())
base = 0
if struct.unpack_from('>I', d, 0)[0] == 0xcafebabe:
    n = struct.unpack_from('>I', d, 4)[0]
    for i in range(n):
        cpu, sub, off, size, al = struct.unpack_from('>iiIII', d, 8 + 20 * i)
        if cpu == 0x01000007:
            base = off; break
    else:
        sys.exit('no x86_64 slice')
magic, cpu, sub, ft, ncmds, sizeofcmds, flags, res = struct.unpack_from('<IiiIIIII', d, base)
assert magic == 0xfeedfacf, hex(magic)
off = base + 32; first = 1 << 62
for i in range(ncmds):
    cmd, cs = struct.unpack_from('<II', d, off)
    if cmd == 0x19:
        nsects = struct.unpack_from('<I', d, off + 64)[0]
        s = off + 72
        for j in range(nsects):
            soff = struct.unpack_from('<I', d, s + 48)[0]
            if soff and base + soff < first: first = base + soff
            s += 80
    off += cs
end = base + 32 + sizeofcmds
name = lib.encode() + b'\0'
cs = (24 + len(name) + 7) & ~7
room = first - end
print('room', room, 'need', cs)
if room < cs: sys.exit('no room')
cmd = struct.pack('<IIIIII', 0xc, cs, 24, 2, 0x10000, 0x10000) + name
cmd += b'\0' * (cs - len(cmd))
d[end:end + cs] = cmd
struct.pack_into('<II', d, base + 16, ncmds + 1, sizeofcmds + cs)
open(dst, 'wb').write(d)
print('written', dst)
