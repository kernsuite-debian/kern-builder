# dp3: DP3 needs 4 polarisations, so the main test runs on a WSRT MS made by
# makems (14 antennas, 36 x 10 min, 8 channels, XX XY YX YY) with random DATA,
# weights and flags; msoverview also runs on the real MeerKAT test MS (KTEST_MS).
#  1. averager (2 channels x 2 times): shape + values must match numpy's
#     weighted mean of the unflagged input
#  2. predict a 1 Jy point source at the phase centre: visibilities must be
#     real and identical on every baseline/channel (no beam)
#  3. gaincal on that model with antenna 3 corrupted by 2 e^{0.5i}: must
#     recover amplitude 2 / phase 0.5 rad for it and 1 for the others
#  4. aoflagger step (Ubuntu's AOFlagger library) runs and keeps the flags
#  5. the Python module imports
set -o pipefail
[ -n "${MS:-}" ] || { echo "dp3 needs KTEST_MS"; exit 1; }
apt-get install -y -qq --no-install-recommends python3-h5py makems casacore-data >/dev/null
cd /tmp
msoverview in="$MS" | tail -3
cp -a /tests/data/makems/WSRT_ANTENNA .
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
export SIM=/tmp/sim.MS_p0

python3 - <<'PY'
import os, numpy as np
import casacore.tables as pt
t = pt.table(os.environ["SIM"], readonly=False, ack=False)
rng = np.random.default_rng(1)
d = t.getcol("DATA")
t.putcol("DATA", (rng.normal(size=d.shape) + 1j * rng.normal(size=d.shape)).astype(d.dtype))
# DP3 flags all correlations of a sample when one is flagged, so flag per sample
t.putcol("FLAG", np.repeat(rng.random(d.shape[:2] + (1,)) < 0.2, d.shape[2], axis=2))
if "WEIGHT_SPECTRUM" in t.colnames():
    t.putcol("WEIGHT_SPECTRUM", rng.uniform(0.5, 2, d.shape).astype("float32"))
print(f"sim MS: {t.nrows()} rows, DATA {d.shape}, WEIGHT_SPECTRUM: {'WEIGHT_SPECTRUM' in t.colnames()}")

ra, dec = pt.table(os.environ["SIM"] + "/FIELD", ack=False).getcol("PHASE_DIR")[0, 0]
def sexa(x):            # x in hours or degrees -> (a, b, c), rounded to 1e-6 s
    us = round(abs(x) * 3600e6)
    return us // 3600_000000, us // 60_000000 % 60, us % 60_000000 / 1e6
hh, mm, ss = sexa(np.degrees(ra % (2 * np.pi)) / 15)
sg = "-" if dec < 0 else "+"
dd, dm, ds = sexa(np.degrees(dec))
open("/tmp/pt.skymodel", "w").write(
    "FORMAT = Name, Type, Ra, Dec, I, ReferenceFrequency='1e9', SpectralIndex='[]'\n"
    f"pt, POINT, {hh:02d}:{mm:02d}:{ss:09.6f}, {sg}{dd:02d}.{dm:02d}.{ds:09.6f}, 1.0, , \n")
print(open("/tmp/pt.skymodel").read())
PY

# 1. averager
DP3 msin=$SIM msout=/tmp/avg.ms steps=[avg] avg.type=averager \
    avg.freqstep=2 avg.timestep=2 | tail -2
python3 - <<'PY'
import os, numpy as np
import casacore.tables as pt
t = pt.table(os.environ["SIM"], ack=False)
a = pt.table("/tmp/avg.ms", ack=False)
nbl = len(set(zip(t.getcol("ANTENNA1"), t.getcol("ANTENNA2"))))
ntime = len(set(t.getcol("TIME")))
print(f"averaged: {t.nrows()} -> {a.nrows()} rows, DATA {a.getcol('DATA').shape}")
assert a.nrows() == nbl * ntime // 2 and a.getcol("DATA").shape[1:] == (4, 4)
wcol = "WEIGHT_SPECTRUM" if "WEIGHT_SPECTRUM" in t.colnames() else None
worst = 0.0
for a1, a2 in [(0, 1), (2, 5), (7, 13)]:
    q = t.query(f"ANTENNA1=={a1} && ANTENNA2=={a2}", sortlist="TIME")
    d, f = q.getcol("DATA"), q.getcol("FLAG")
    w = (q.getcol(wcol) if wcol else np.ones(d.shape)) * ~f
    num = (d * w).reshape(len(d) // 2, 2, 4, 2, 4).sum(axis=(1, 3))
    den = w.reshape(len(d) // 2, 2, 4, 2, 4).sum(axis=(1, 3))
    r = a.query(f"ANTENNA1=={a1} && ANTENNA2=={a2}", sortlist="TIME")
    got, gf = r.getcol("DATA"), r.getcol("FLAG")
    ok = (den > 0) & ~gf
    want = num[ok] / den[ok]
    err = np.max(np.abs(got[ok] - want) / np.maximum(np.abs(want), 1e-6))
    worst = max(worst, err)
    print(f"  baseline {a1}-{a2}: {ok.sum()} averaged points, max rel. error {err:.2e}")
    assert ok.sum() > 200 and (gf == (den == 0)).all()
assert worst < 1e-4, worst
PY

# 2. predict the point source into a new column
DP3 msin=/tmp/avg.ms msout=. msout.datacolumn=MODEL_PT steps=[predict] \
    predict.sourcedb=/tmp/pt.skymodel | tail -2
# 3. corrupt antenna 3 with a known gain (2 e^{0.5i}) and solve for it
python3 - <<'PY'
import numpy as np, casacore.tables as pt
t = pt.table("/tmp/avg.ms", readonly=False, ack=False)
m, a1, a2 = t.getcol("MODEL_PT"), t.getcol("ANTENNA1"), t.getcol("ANTENNA2")
g = np.ones(14, complex); g[3] = 2 * np.exp(0.5j)
t.putcol("DATA", (g[a1] * np.conj(g[a2]))[:, None, None] * m)   # DATA was checked in 1.
PY
DP3 msin=/tmp/avg.ms msin.datacolumn=DATA msout=. msout.datacolumn=CAL_OUT \
    steps=[cal] cal.type=gaincal cal.caltype=diagonal cal.sourcedb=/tmp/pt.skymodel \
    cal.parmdb=/tmp/sol.h5 cal.solint=1 cal.maxiter=50 | tail -2
# 4. aoflagger step
DP3 msin=$SIM msout=/tmp/flagged.ms steps=[aoflag] aoflag.type=aoflagger | tail -2

python3 - <<'PY'
import os, numpy as np, h5py
import casacore.tables as pt
a = pt.table("/tmp/avg.ms", ack=False)
m = a.getcol("MODEL_PT")
xx = m[..., 0]
print(f"predict: XX mean {xx.mean():.6f}, spread {np.ptp(xx.real):.2e}, "
      f"max |imag| {np.abs(xx.imag).max():.2e}, max |XX-YY| {np.abs(m[..., 0] - m[..., 3]).max():.2e}")
assert abs(xx.real.mean()) > 0.1 and np.ptp(xx.real) < 1e-4 * abs(xx.real.mean())
assert np.abs(xx.imag).max() < 1e-4 * abs(xx.real.mean())
assert np.allclose(m[..., 0], m[..., 3], atol=1e-6)

with h5py.File("/tmp/sol.h5") as f:
    sol = f["sol000"]
    amp, ph = sol["amplitude000/val"][()], sol["phase000/val"][()]
    axes = sol["amplitude000/val"].attrs["AXES"].decode().split(",")
ant = axes.index("ant")
a3, p3 = np.take(amp, 3, axis=ant), np.take(ph, 3, axis=ant)
rest = np.delete(amp, 3, axis=ant)
dphi = np.take(ph, 3, axis=ant) - np.take(ph, 0, axis=ant)
print(f"gaincal ({amp.size} solutions, axes {axes}): antenna 3 amplitude "
      f"{np.nanmin(a3):.6f}..{np.nanmax(a3):.6f} (want 2), others {np.nanmin(rest):.6f}..{np.nanmax(rest):.6f} (want 1), "
      f"phase vs antenna 0 {np.nanmin(np.abs(dphi)):.6f}..{np.nanmax(np.abs(dphi)):.6f} rad (want 0.5)")
assert np.allclose(a3, 2, atol=1e-3) and np.allclose(rest, 1, atol=1e-3)
assert np.allclose(np.abs(dphi), 0.5, atol=1e-3)

f0 = pt.table(os.environ["SIM"], ack=False).getcol("FLAG")
f1 = pt.table("/tmp/flagged.ms", ack=False).getcol("FLAG")
print(f"aoflagger: flagged {f0.mean():.3f} -> {f1.mean():.3f}")
assert f1.shape == f0.shape and (f1 | ~f0).all()

import dp3, dp3.parameterset
ps = dp3.parameterset.ParameterSet()
print("python3-dp3 imports:", [n for n in dir(dp3) if not n.startswith("_")])
print("dp3 OK")
PY
