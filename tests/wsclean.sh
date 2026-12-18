# wsclean:
#   1. known sky, on a full 6 h WSRT track made by makems: a 1 Jy point source
#      at pixel (y,x)=(100,150) is predicted into the MS (wsclean -predict) and
#      imaged with the default w-gridder and with IDG in CPU mode
#      (wsclean -> idg); both must find it at that pixel at ~1 Jy.
#   2. EveryBeam's MeerKAT primary beam (C++), on the MeerKAT test MS: ~1 at
#      the pointing centre and lower towards the corner, and the beam-corrected
#      image is written. Only when wsclean is built with EveryBeam (KERN-11).
# The beam test needs KTEST_MS (a MeerKAT MS). Images are saved in /out.
apt-get install -y -qq --no-install-recommends wsclean python3-astropy python3-numpy \
    python3-casacore makems casacore-data >/dev/null
wsclean --version | head -3
beam=0; ldd /usr/bin/wsclean /usr/lib/libwsclean*.so* 2>/dev/null | grep -q everybeam && beam=1
[ $beam = 0 ] || [ -n "${MS:-}" ] || { echo "wsclean beam test needs KTEST_MS"; exit 1; }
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
makems wsrt.cfg > makems.log 2>&1 || { tail -20 makems.log; exit 1; }
SIM=/tmp/sim.MS_p0
grid="-size 256 256 -scale 5asec"

# template image -> model with one 1 Jy pixel -> predict -> DATA
wsclean $grid -niter 0 -name tmpl $SIM > tmpl.log 2>&1 || { tail -20 tmpl.log; exit 1; }
python3 - <<'PY'
from astropy.io import fits
with fits.open("tmpl-dirty.fits") as h:
    h[0].data[...] = 0.0
    h[0].data[..., 100, 150] = 1.0
    h.writeto("pt-model.fits", overwrite=True)
PY
wsclean $grid -predict -name pt $SIM > predict.log 2>&1 || { tail -20 predict.log; exit 1; }
python3 - <<'PY'
from casacore.tables import table
t = table("/tmp/sim.MS_p0", readonly=False, ack=False)
t.putcol("DATA", t.getcol("MODEL_DATA")); t.close()
PY
clean="$grid -data-column DATA -niter 1000 -mgain 0.8 -auto-threshold 3 -no-update-model-required"
wsclean $clean -name std $SIM                            > std.log 2>&1 || { tail -20 std.log; exit 1; }
wsclean $clean -gridder idg -idg-mode cpu -name idg $SIM > idg.log 2>&1 || { tail -20 idg.log; exit 1; }

# MeerKAT primary beam from EveryBeam
if [ $beam = 1 ]; then
    wsclean -size 256 256 -scale 20asec -channel-range 0 512 -niter 0 -pol I \
        -apply-primary-beam -name pb "$MS" > pb.log 2>&1 || { tail -20 pb.log; exit 1; }
fi

python3 - <<'PY'
import glob
import numpy as np
from astropy.io import fits
for name in ["std-image.fits", "idg-image.fits"]:
    d = fits.getdata(name).squeeze()
    y, x = np.unravel_index(np.nanargmax(d), d.shape)
    print(f"{name:15s} peak {d[y, x]:.3f} Jy at (y,x)=({y},{x})")
    assert (y, x) == (100, 150), name + ": source in the wrong place"
    assert 0.9 < d[y, x] < 1.1, name + ": source flux wrong"
beams = sorted(glob.glob("pb-beam*.fits"))
if beams:
    beam = np.abs(fits.getdata(beams[0]).squeeze())
    c, corner = beam[128, 128], beam[0, 0]
    print(f"MeerKAT beam ({beams[0]}): centre {c:.3f}  corner {corner:.3f}")
    assert 0.9 < c < 1.1 and corner < c, "primary beam shape looks wrong"
    assert np.isfinite(fits.getdata("pb-image-pb.fits")).any(), "no beam-corrected image"
else:
    print("no EveryBeam in this wsclean, beam test skipped")
print("wsclean OK")
PY
cp -a /tmp/*.fits /out/ 2>/dev/null || true
