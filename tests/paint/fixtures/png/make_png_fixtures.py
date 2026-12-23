# Generates the PNG decoder fixtures in this directory: an encoder that does not share code with ambergate (the
# standard library's zlib at level 9, so the streams use dynamic Huffman blocks, and its own filter and Adam7 code
# written from the PNG specification). Each case writes NAME.png and NAME.txt; the .txt holds the expected 8-bit RGBA
# of every pixel as rrggbbaa hex, one image row per line. Run: python3 make_png_fixtures.py
# (A wj-native generator needs a dynamic-Huffman deflate encoder, which ambergate does not have yet.)
import struct, zlib, sys

W, H = 9, 7  # 9 by 7 reaches every Adam7 pass with unequal pass sizes

ADAM7 = [(0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4), (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2)]

def lcg(seed):
    s = seed
    while True:
        s = (s * 1103515245 + 12345) & 0x7FFFFFFF
        yield (s >> 8)

def chunk(kind, data):
    body = kind + data
    return struct.pack('>I', len(data)) + body + struct.pack('>I', zlib.crc32(body) & 0xFFFFFFFF)

def paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c

def filter_rows(rows, bpp):
    out = bytearray()
    prev = bytes(len(rows[0])) if rows else b''
    for i, row in enumerate(rows):
        ft = i % 5
        out.append(ft)
        for j, x in enumerate(row):
            a = row[j - bpp] if j >= bpp else 0
            b = prev[j]
            c = prev[j - bpp] if j >= bpp else 0
            if ft == 0: v = x
            elif ft == 1: v = x - a
            elif ft == 2: v = x - b
            elif ft == 3: v = x - (a + b) // 2
            else: v = x - paeth(a, b, c)
            out.append(v & 255)
        prev = row
    return bytes(out)

def pack(samples, depth):
    if depth == 8:
        return bytes(samples)
    if depth == 16:
        return b''.join(struct.pack('>H', s) for s in samples)
    per = 8 // depth
    out = bytearray()
    for i in range(0, len(samples), per):
        b = 0
        for k in range(per):
            v = samples[i + k] if i + k < len(samples) else 0
            b |= v << (8 - depth * (k + 1))
        out.append(b)
    return bytes(out)

def scale(v, depth):
    top = (1 << depth) - 1
    return v if depth == 8 else (v * 255 + top // 2) // top

def make(name, ctype, depth, interlace=False, trns_mode=None):
    chans = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[ctype]
    top = (1 << depth) - 1
    # Deterministic samples (not Python's randomized hash): derive the seed from the name's bytes.
    seed = sum(ord(c) * (i + 1) for i, c in enumerate(name))
    rnd = lcg(seed)
    pix = [[[next(rnd) % (top + 1) for _ in range(chans)] for _ in range(W)] for _ in range(H)]
    palette = None
    trns = b''
    if ctype == 3:
        n = 1 << depth if depth < 8 else 37
        prng = lcg(seed + 99)
        palette = [(next(prng) % 256, next(prng) % 256, next(prng) % 256) for _ in range(n)]
        for y in range(H):
            for x in range(W):
                pix[y][x][0] %= n
        if trns_mode:
            trns = bytes([next(prng) % 256 for _ in range(min(n, 5))])  # fewer entries than the palette
    key = None
    if ctype in (0, 2) and trns_mode:
        key = list(pix[2][3])  # the pixel at (3, 2) is the transparent color; others may match by chance too
        trns = b''.join(struct.pack('>H', k) for k in key)
    expect = []
    for y in range(H):
        row = []
        for x in range(W):
            s = pix[y][x]
            if ctype == 0: r = g = b = scale(s[0], depth); a = 255
            elif ctype == 2: r, g, b = (scale(v, depth) for v in s); a = 255
            elif ctype == 3:
                r, g, b = palette[s[0]]; a = trns[s[0]] if s[0] < len(trns) else 255
            elif ctype == 4: r = g = b = scale(s[0], depth); a = scale(s[1], depth)
            else: r, g, b, a = (scale(v, depth) for v in s)
            if key is not None and s == key: a = 0
            row.append('%02x%02x%02x%02x' % (r, g, b, a))
        expect.append(' '.join(row))
    bpp = max(1, chans * depth // 8)
    if not interlace:
        rows = [pack([v for p in pix[y] for v in p], depth) for y in range(H)]
        raw = filter_rows(rows, bpp)
    else:
        raw = b''
        for (x0, y0, dx, dy) in ADAM7:
            ys = list(range(y0, H, dy)); xs = list(range(x0, W, dx))
            if not ys or not xs:
                continue
            rows = [pack([v for x in xs for v in pix[y][x]], depth) for y in ys]
            raw += filter_rows(rows, bpp)
    z = zlib.compress(raw, 9)
    half = len(z) // 2
    png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', W, H, depth, ctype, 0, 0, 1 if interlace else 0))
    png += chunk(b'gAMA', struct.pack('>I', 45455)) + chunk(b'tEXt', b'Comment\x00fixture')
    if palette:
        png += chunk(b'PLTE', bytes(v for c in palette for v in c))
    if trns:
        png += chunk(b'tRNS', trns)
    png += chunk(b'IDAT', z[:half]) + chunk(b'IDAT', z[half:]) + chunk(b'IEND', b'')
    open(name + '.png', 'wb').write(png)
    open(name + '.txt', 'w').write('\n'.join(expect) + '\n')

CASES = []
for d in (1, 2, 4, 8, 16): CASES.append(('gray%d' % d, 0, d, False, False))
for d in (8, 16): CASES.append(('rgb%d' % d, 2, d, False, False))
for d in (1, 2, 4, 8): CASES.append(('pal%d' % d, 3, d, False, False))
for d in (8, 16): CASES.append(('graya%d' % d, 4, d, False, False))
for d in (8, 16): CASES.append(('rgba%d' % d, 6, d, False, False))
CASES += [('gray1-adam7', 0, 1, True, False), ('rgb8-adam7', 2, 8, True, False), ('pal4-adam7', 3, 4, True, True),
          ('rgba16-adam7', 6, 16, True, False), ('gray8-trns', 0, 8, False, True), ('gray16-trns', 0, 16, False, True),
          ('rgb8-trns', 2, 8, False, True), ('pal8-trns', 3, 8, False, True), ('rgb16-trns-adam7', 2, 16, True, True)]
for c in CASES:
    make(*c)
print(len(CASES), 'fixtures written')
