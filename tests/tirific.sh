# tirific: run the shipped example (ESO 121-G6) without fitting (LOOPS=0):
# the model cube from the example's disc parameters must be written and must
# overlap the galaxy's emission in the real data cube.
apt-get install -y -qq --no-install-recommends python3-astropy python3-numpy >/dev/null
[ ! -e /usr/bin/eso121-g6.fits ] && [ ! -e /usr/bin/tirific.def ]
mkdir -p /tmp/tf && cd /tmp/tf && cp /usr/share/tirific/examples/* .
sed -i -e 's/^PROMPT=.*/PROMPT= 0/' -e 's/^NCORES=.*/NCORES= 2/' -e 's/^LOOPS=.*/LOOPS= 0/' \
       -e 's/^GR_DEVICE=.*/GR_DEVICE=/' tirific.def
# tirific's main() returns 1 on success and 0 on error (upstream quirk).
rc=0; timeout 900 tirific deffile=tirific.def < /dev/null > tirific.log 2>&1 || rc=$?
[ $rc = 1 ] || { tail -30 tirific.log; echo "tirific exit code $rc"; exit 1; }
tail -3 tirific.log
python3 - <<'PY'
import numpy as np
from astropy.io import fits
d = np.nan_to_num(fits.getdata("eso121-g6.fits").squeeze())
m = np.nan_to_num(fits.getdata("eso121-g6_out_00.fits").squeeze())
assert m.shape == d.shape and m.max() > 0, "empty model"
on = m > 0.1 * m.max()
r = np.corrcoef(d[on], m[on])[0, 1] if on.sum() > 10 else 0
print(f"model pixels: {on.sum()}, data mean on-model {d[on].mean():.4f} vs off {d[~on].mean():.4f}, corr {r:.2f}")
assert d[on].mean() > 5 * abs(d[~on].mean()) and d[on].mean() > 0, "model does not overlap the galaxy"
print("tirific OK")
PY
cp -a eso121-g6_out_00.fits /out/ 2>/dev/null || true
