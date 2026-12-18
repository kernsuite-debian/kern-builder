# makems: create a WSRT MS from the upstream test config (Stimela uses makems
# to make empty MSs for simulation) and check its shape with python-casacore.
command -v makems
cd /tmp && cp -a /tests/data/makems/WSRT_ANTENNA .
cat > wsrt.cfg <<CFG
StartFreq=1.4e9
StepFreq=125e3
StartTime=2000/02/09/00:21:40
StepTime=600
RightAscension=0:0:0
Declination=60.0.0
NBands=1
NFrequencies=64
NTimes=72
NParts=1
WriteImagerColumns=T
WriteAutoCorr=T
AntennaTableName=WSRT_ANTENNA
MSName=WSRT.MS
MSDesPath=.
CFG
makems wsrt.cfg
apt-get install -y -qq --no-install-recommends python3-casacore >/dev/null
python3 - <<'PY'
from casacore import tables
t = tables.table("/tmp/WSRT.MS_p0", ack=False)
nant = tables.table(t.getkeyword("ANTENNA"), ack=False).nrows()
nrow, shape = t.nrows(), t.getcell("DATA", 0).shape
print("ants", nant, "rows", nrow, "DATA cell", shape, "cols", sorted(c for c in t.colnames() if "DATA" in c))
assert nant == 14
assert nrow == 72 * nant * (nant + 1) // 2, nrow
assert shape == (64, 4), shape
assert "MODEL_DATA" in t.colnames() and "CORRECTED_DATA" in t.colnames()
pol = tables.table(t.getkeyword("POLARIZATION"), ack=False)
assert list(pol.getcell("CORR_TYPE", 0)) == [9, 10, 11, 12]  # XX XY YX YY
assert pol.getcell("CORR_PRODUCT", 0).tolist() == [[0, 0], [0, 1], [1, 0], [1, 1]]
print("makems OK")
PY
