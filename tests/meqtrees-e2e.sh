# End to end, the way Stimela's simulator uses KERN: makems makes an empty MS,
# tigger-lsm writes a sky model, meqtree-pipeliner compiles Cattery's
# turbo-sim.py and the meqserver (timba C++) predicts it into MODEL_DATA.
# The visibilities are checked against the analytic answer, then imaged with
# lwimager (casarest). Needs: makems timba cattery tigger-lsm kittens casarest.
apt-get install -y -qq --no-install-recommends python3-casacore makems casarest casacore-data >/dev/null
cd /tmp && cp -a /tests/data/makems/WSRT_ANTENNA .
cat > wsrt.cfg <<CFG
StartFreq=1.4e9
StepFreq=1e6
StartTime=2000/02/09/00:21:40
StepTime=600
RightAscension=0:0:0
Declination=60.0.0
NBands=1
NFrequencies=8
NTimes=36
NParts=1
WriteImagerColumns=T
WriteAutoCorr=F
AntennaTableName=WSRT_ANTENNA
MSName=sim.MS
MSDesPath=.
CFG
makems wsrt.cfg
# 1 Jy at the phase centre, 0.5 Jy 0.1 deg north of it.
printf '#format: name ra_d dec_d i\nA 0.0 60.0 1.0\nB 0.0 60.1 0.5\n' > sky.txt
tigger-convert -f sky.txt sky.lsm.html
cat > sim.tdl.conf <<CFG
[sim]
ms_sel.msname = /tmp/sim.MS_p0
ms_sel.output_column = MODEL_DATA
ms_sel.tile_size = 8
sim_mode = sim only
me.sky.TiggerSkyModel = 1
tiggerlsm.filename = /tmp/sky.lsm.html
me.use_smearing = 0
noise_stddev = None
CFG
timeout 600 meqtree-pipeliner.py -c sim.tdl.conf "[sim]" \
    /usr/lib/python3/dist-packages/Cattery/Siamese/turbo-sim.py =_simulate_MS 2>&1 | tail -25
python3 - <<'PY'
import numpy as np
from casacore import tables
t = tables.table("/tmp/sim.MS_p0", ack=False)
vis, uvw = t.getcol("MODEL_DATA"), t.getcol("UVW")
freq = tables.table(t.getkeyword("SPECTRAL_WINDOW"), ack=False).getcol("CHAN_FREQ")[0]
# Expected (MeqTrees sign convention): V = 1 + 0.5 exp(+2 pi i (u l + v m + w (n-1)) / lambda),
# the same in XX and YY.
ra0, dec0, dec1 = 0.0, np.radians(60.0), np.radians(60.1)
l, m = 0.0, np.sin(dec1) * np.cos(dec0) - np.cos(dec1) * np.sin(dec0)
n = np.sqrt(1 - l * l - m * m)
lam = 299792458.0 / freq
ph = 2j * np.pi * (uvw[:, 0, None] * l + uvw[:, 1, None] * m + uvw[:, 2, None] * (n - 1)) / lam[None, :]
exp = 1.0 + 0.5 * np.exp(ph)
xx, yy, xy = vis[..., 0], vis[..., 3], vis[..., 1]
print("rows", len(vis), "max |XX|", abs(xx).max(), "min |XX|", abs(xx).min())
assert abs(xx).max() > 0.1, "MODEL_DATA is empty: nothing was simulated"
err = abs(xx - exp).max()
print("max |XX - analytic| = %.3g" % err)
assert err < 1e-4, "simulated visibilities disagree with the analytic sky"
assert abs(xx - yy).max() < 1e-6 and abs(xy).max() < 1e-6, "unpolarised sky should give XX=YY, XY=0"
print("turbo-sim MODEL_DATA matches the analytic 2-source sky OK")
PY
lwimager ms=/tmp/sim.MS_p0 data=MODEL_DATA operation=image mode=mfs weight=natural \
    npix=256 cellsize=30arcsec stokes=I fits=/tmp/sim.fits 2>&1 | tail -3
python3 - <<'PY'
import numpy as np
from casacore import images
d = images.image("/tmp/sim.fits").getdata()[0, 0]
peak = np.unravel_index(np.argmax(d), d.shape)
print("image peak %.3f at %s (centre %s)" % (d.max(), peak, (d.shape[0] // 2, d.shape[1] // 2)))
assert 0.9 < d.max() < 1.1, "1 Jy source not recovered"
assert max(abs(peak[0] - d.shape[0] // 2), abs(peak[1] - d.shape[1] // 2)) <= 1, "peak not at phase centre"
print("meqtrees end-to-end OK")
PY
# Keep the results for a look in Tigger: sky model, simulated MS, image.
cp -a /tmp/sky.lsm.html /tmp/sim.MS_p0 /tmp/sim.fits /out/
