#!/usr/bin/env python3
"""Regenerates bomb.png: a valid 1 by 1 RGB PNG whose IDAT is a zlib stream of 4 MiB of zeros (a DEFLATE bomb).

The header promises 4 bytes of scanline data; the stream inflates to 4,194,304. A decoder that caps inflate output at
the header-derived size refuses it. Standard library only. Run from the repository root:
  python3 tests/paint/fixtures/hostile/make_hostile_fixtures.py
"""
import struct, zlib, os

def chunk(kind, data):
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

ihdr = struct.pack(">IIBBBBB", 1, 1, 8, 2, 0, 0, 0)
idat = zlib.compress(bytes(4 * 1024 * 1024), 9)
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "bomb.png")
open(out, "wb").write(png)
print(out, len(png), "bytes;", len(idat), "byte IDAT")
