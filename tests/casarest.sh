# casarest: lwimager (used by Cattery's Meow for imaging) images a real MS.
command -v lwimager
[ -n "${MS:-}" ] || { echo "no MS given (KTEST_MS)"; exit 0; }
cd /tmp
# Channel 0 of the test MS is fully flagged (MeerKAT band edge), so image
# 100 unflagged channels from mid-band as one MFS plane.
lwimager ms="$MS" data=DATA operation=image mode=mfs weight=natural \
    chanstart=2000 nchan=100 chanstep=1 img_nchan=1 \
    npix=128 cellsize=30arcsec stokes=I fits=lw.fits 2>&1 | tail -15
[ -s lw.fits ] || { echo "lwimager wrote no FITS image"; exit 1; }
python3 - <<'PY'
import numpy as np
from casacore import images
im = images.image("/tmp/lw.fits")
d = im.getdata()
print("image shape", d.shape, "max", float(np.nanmax(d)))
assert np.isfinite(d).all() and np.nanmax(np.abs(d)) > 0, "image empty or non-finite"
print("casarest lwimager OK")
PY
