# sofia2: a 64^3 noise cube (sigma 1) with one Gaussian source (peak 8 sigma)
# at pixel (x,y,z)=(40,24,32); SoFiA must find exactly that one source there.
apt-get install -y -qq --no-install-recommends python3-astropy python3-numpy >/dev/null
mkdir -p /tmp/sf && cd /tmp/sf
python3 - <<'PY'
import numpy as np
from astropy.io import fits
rng = np.random.default_rng(1)
z, y, x = np.mgrid[0:64, 0:64, 0:64]
cube = rng.normal(0, 1, (64, 64, 64)) + 8 * np.exp(-((x-40)**2 + (y-24)**2) / (2*2.0**2) - (z-32)**2 / (2*3.0**2))
h = fits.Header()
for k, v in dict(CTYPE1="RA---SIN", CRPIX1=32, CRVAL1=150.0, CDELT1=-0.002, CUNIT1="deg",
                 CTYPE2="DEC--SIN", CRPIX2=32, CRVAL2=-30.0, CDELT2=0.002, CUNIT2="deg",
                 CTYPE3="FREQ", CRPIX3=1, CRVAL3=1.4e9, CDELT3=1e5, CUNIT3="Hz",
                 BUNIT="Jy/beam", BMAJ=0.006, BMIN=0.006, BPA=0.0).items():
    h[k] = v
fits.writeto("cube.fits", cube.astype("float32"), h, overwrite=True)
PY
cp /usr/share/sofia2/template_par_file.par sofia.par
sed -i -e 's|^input.data *=.*|input.data = /tmp/sf/cube.fits|' \
       -e 's|^output.directory *=.*|output.directory = /tmp/sf|' \
       -e 's|^output.filename *=.*|output.filename = test|' sofia.par
sofia sofia.par > sofia.log 2>&1 || { tail -30 sofia.log; exit 1; }
tail -3 sofia.log
python3 - <<'PY'
import shlex
rows = [shlex.split(l) for l in open("/tmp/sf/test_cat.txt") if l.strip() and not l.startswith("#")]
hdr = [l for l in open("/tmp/sf/test_cat.txt") if l.startswith("#") and " x " in f" {l} "][-1].lstrip("#").split()
print(len(rows), "source(s)")
assert len(rows) == 1, rows
s = dict(zip(hdr, rows[0]))
x, y, z = float(s["x"]), float(s["y"]), float(s["z"])
print(f"found at (x,y,z)=({x:.1f},{y:.1f},{z:.1f})")
assert abs(x-40) < 1 and abs(y-24) < 1 and abs(z-32) < 1.5, (x, y, z)
print("sofia2 OK")
PY
cp -a /tmp/sf/*.fits /tmp/sf/test_cat.txt /out/ 2>/dev/null || true
