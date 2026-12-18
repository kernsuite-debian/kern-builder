# ppgplot: the extension imports against giza and draws numpy data to PNG.
# /out/ppgplot.png: a line plot and a greyscale image, for a look.
# /out/gauss.png: a centred Gaussian filling the whole device; decoded here,
# it must come out centred and mirror-symmetric (catches 2-D array bugs).
cd /tmp
python3 - <<'PY'
import struct, zlib
import numpy as np
import ppgplot as pg

y, x = np.mgrid[-1:1:64j, -1:1:64j]
img = np.exp(-(x**2 + y**2) / 0.1)

assert pg.pgopen("/out/ppgplot.png/PNG") > 0
pg.pgsubp(2, 1)
t = np.linspace(0, 4 * np.pi, 200)
pg.pgenv(0, 4 * np.pi, -1.2, 1.2, 0, 0)
pg.pglab("x", "sin(x)", "ppgplot line")
pg.pgline(t, np.sin(t))
pg.pgenv(0.5, 64.5, 0.5, 64.5, 1, 0)
pg.pglab("", "", "ppgplot image")
pg.pggray_s(img, 1.0, 0.0, 0.5, 0.5, 64.5, 64.5)
pg.pgclos()

assert pg.pgopen("/out/gauss.png/PNG") > 0
pg.pgsvp(0, 1, 0, 1)
pg.pgswin(0.5, 64.5, 0.5, 64.5)
pg.pggray_s(img, 1.0, 0.0, 0.5, 0.5, 64.5, 64.5)
pg.pgclos()

def read_png(fn):
    data = open(fn, "rb").read()
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    w, h, depth, ctype = struct.unpack(">IIBB", data[16:26])
    assert depth == 8 and ctype in (2, 6), (depth, ctype)
    bpp = 3 if ctype == 2 else 4
    idat, pos = b"", 8
    while pos < len(data):
        n, kind = struct.unpack(">I4s", data[pos:pos + 8])
        if kind == b"IDAT":
            idat += data[pos + 8:pos + 8 + n]
        pos += 12 + n
    raw, stride = zlib.decompress(idat), w * bpp
    out, prev = np.zeros((h, stride), np.uint8), np.zeros(stride, np.int32)
    for r in range(h):
        f = raw[r * (stride + 1)]
        line = np.frombuffer(raw, np.uint8, stride, r * (stride + 1) + 1).astype(np.int32)
        if f == 0:
            cur = line
        elif f == 2:
            cur = (line + prev) & 255
        else:
            cur = line.copy()
            for i in range(stride):
                a = cur[i - bpp] if i >= bpp else 0
                b, c = prev[i], (prev[i - bpp] if i >= bpp else 0)
                if f == 1:
                    p = a
                elif f == 3:
                    p = (a + b) // 2
                else:
                    pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                    p = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
                cur[i] = (cur[i] + p) & 255
        out[r], prev = cur, cur
    return out.reshape(h, w, bpp)[:, :, :3].mean(axis=2)

g = read_png("/out/gauss.png")
h, w = g.shape
s = np.abs(g - np.median(g))
yy, xx = np.mgrid[0:h, 0:w]
cy, cx = (s * yy).sum() / s.sum(), (s * xx).sum() / s.sum()
mirror = np.corrcoef(s.ravel(), s[:, ::-1].ravel())[0, 1]
print(f"gauss.png {w}x{h}: centroid ({cx:.1f}, {cy:.1f}), centre ({(w-1)/2}, {(h-1)/2}), "
      f"left-right correlation {mirror:.3f}, contrast {s.max():.0f}")
assert abs(cx - (w - 1) / 2) < 0.02 * w and abs(cy - (h - 1) / 2) < 0.02 * h
assert mirror > 0.98 and s.max() > 200
print("ppgplot OK")
PY
