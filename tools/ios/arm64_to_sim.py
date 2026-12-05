"""Copy a static library built for iOS devices (arm64), relabelled as iOS Simulator.

Godot 4.7.2's official iOS template ships its simulator library for x86_64 only,
and iOS 27 simulators no longer run x86_64 apps. Device and simulator share the
arm64 instruction set and calling convention; what differs is the platform tag
in each object's LC_BUILD_VERSION load command (2 = iOS, 7 = iOS Simulator).
This rewrites that one field in place, so sizes and the archive's symbol table
stay valid. Used only for simulator testing (tools/ios_sim.sh); device and
TestFlight builds use the untouched library.

  python3 -I tools/ios/arm64_to_sim.py <device-libgodot.a> <output.a>
"""
import struct, sys
src, dst = sys.argv[1], sys.argv[2]
data = bytearray(open(src, 'rb').read())
assert data[:8] == b'!<arch>\n'
pos = 8; patched = 0; vmin = 0; members = 0
while pos < len(data):
    hdr = data[pos:pos+60]
    name = hdr[:16].decode().strip(); size = int(hdr[48:58])
    body = pos + 60; off = 0
    if name.startswith('#1/'):
        off = int(name[3:])
    mo = body + off
    if struct.unpack_from('<I', data, mo)[0] == 0xfeedfacf:
        members += 1
        ncmds = struct.unpack_from('<I', data, mo + 16)[0]
        p = mo + 32
        for _ in range(ncmds):
            cmd, cs = struct.unpack_from('<II', data, p)
            if cmd == 0x32:
                plat = struct.unpack_from('<I', data, p + 8)[0]
                if plat == 2:
                    struct.pack_into('<I', data, p + 8, 7); patched += 1
            elif cmd == 0x25:
                vmin += 1
            p += cs
    pos = body + size + (size & 1)
open(dst, 'wb').write(data)
print('members', members, 'patched', patched, 'version_min', vmin)
