"""Rebuild the phone mount channels from the 1.2.1 model.
Usage: python tools/mount_edm.py path/to/1.2.1.edm output.edm
Only the animation nodes, argument count and type dictionary change.
"""
from hashlib import sha256
from math import radians, sin, cos
from pathlib import Path
import struct
import sys
import edm_read as edm

BASE = "380840df204460dcb2fa7b5a44654832f3c9da8de2e6382f651ad1661ef20a93"
FIRST = 1100
TRAVEL = 0.004
FRAMES = [(0., 0), (0.1, -1), (0.5, 0), (0.9, 1), (1., 0)]


def u(*values):
    return struct.pack("<%dI" % len(values), *values)


def key(t, values):
    return struct.pack("<%dd" % (len(values)+1), t, *values)


def convert(data):
    if sha256(data).hexdigest() != BASE:
        raise ValueError("Expected the original 1.2.1 phone EDM")
    r = edm.R(data)
    r.p = 5
    length = r.u32()
    strings = data[r.p:r.p+length]
    r.p += length
    r.strings = strings.decode("ascii").split("\0")[:-1]
    after_strings = r.p
    # Both type indices are empty in the source model.
    assert r.u32() == r.u32() == 0
    edm.read_named(r)
    end_root = r.p
    assert r.u32() == 174
    edm.read_named(r)  # scene root
    edm.read_named(r)  # clamp
    extra = b"model::ArgPositionNode\0"
    out = bytearray(data[:5]+u(length+len(extra))+strings+extra)
    out += data[after_strings:end_root-4]+u(FIRST+3)+data[end_root:r.p]
    pitch = radians(12)
    for name, index in (("Roll", 1), ("Pitch", 0), ("Yaw", 2)):
        start = r.p
        node = edm.read_named(r)
        assert node["name"] == name and node["rot"][0][0] == index
        # Preserve the original transform base. Replace the single rotation
        # track and both empty tracks, including all three array lengths.
        end_base = r.p - (5*4 + 3*40)
        assert data[end_base:end_base+16] == u(0, 1, index, 3)
        if name == "Roll":
            out += data[start:end_base]+u(0, 1, FIRST+index, len(FRAMES))
            for frame, direction in FRAMES:
                out += key(frame, node["rot"][0][1][direction+1][1])
            out += u(0)
        else:
            out += u(len(r.strings))+data[start+4:end_base]+u(1, FIRST+index, len(FRAMES))
            # Cockpit coordinates: X forward, Y up, Z right. Both vectors
            # lie in the 12 degree screen plane, before the parent roll.
            axis = (sin(pitch), cos(pitch), 0) if name == "Pitch" else (0, 0, -1)
            for frame, direction in FRAMES:
                out += key(frame, [direction*TRAVEL*x for x in axis])
            out += u(0, 0)
    out += data[r.p:]
    return out


if __name__ == "__main__":
    source, target = map(Path, sys.argv[1:])
    if source.resolve() == target.resolve():
        raise ValueError("Keep the source EDM separate")
    target.write_bytes(convert(source.read_bytes()))
