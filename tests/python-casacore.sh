# python-casacore: imports, measures wired to casacore-data, and a real MS read
# into numpy (this is where a numpy 2 / Python 3.14 break would show).
python3 - <<'EOF'
import os, numpy as np
import casacore.tables as pt, casacore.measures as pm, casacore.quanta as qa
print("numpy", np.__version__)
dm = pm.measures()
print("MeerKAT position:", dm.observatory("MeerKAT"))   # needs casacore-data
print("quanta:", qa.quantity("1.5km").get("m"))

ms = os.environ.get("MS")
if ms:
    t = pt.table(ms, ack=False)
    print("rows:", t.nrows(), "cols:", len(t.colnames()))
    assert t.nrows() > 0
    data = t.getcol("DATA", startrow=0, nrow=min(100, t.nrows()))
    assert np.iscomplexobj(data), data.dtype
    print("DATA", data.shape, data.dtype, "mean |V| =", float(np.abs(data).mean()))
    uvw = t.getcol("UVW"); assert uvw.shape[1] == 3
    # write path: put a column back and read it again
    t.close(); t = pt.table(ms, readonly=False, ack=False)
    flags = t.getcol("FLAG", 0, 10); t.putcol("FLAG", flags, 0, 10)
    t.close()
    print("MS read/write OK")
else:
    print("no MS given (KTEST_MS), skipping MS checks")
EOF

# Regression (casacore 3.8 Path::addDirectory): a reference table stored inside
# its parent, like MSIter's MS/SORTED_TABLE, must reopen via the parent's keyword.
[ -n "${MS:-}" ] && python3 - <<'PY'
import os
from casacore.tables import table
ms = table(os.environ["MS"], readonly=False, ack=False)
s = ms.sort("TIME, ANTENNA1, ANTENNA2")
s.rename(os.path.join(os.environ["MS"], "SORTED_TEST"))
s.flush(); ms.putkeyword("SORTED_TEST", s); s.close(); ms.close()
ms = table(os.environ["MS"], ack=False)
r = table(ms.getkeyword("SORTED_TEST"), ack=False)
assert r.nrows() == ms.nrows(), (r.nrows(), ms.nrows())
print("reference subtable reopened OK:", r.nrows(), "rows")
PY
