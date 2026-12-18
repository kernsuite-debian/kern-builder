# meqtrees-cattery: frameworks import; Calico works without Purr (needs PyQt4);
# DataTiler indexes with a tuple (numpy >= 1.23); and Timba can load the
# StefCal pynode script (the meqkernel fix in timba 1.11-2kern1).
python3 - <<'PY'
import sys, numpy
import Cattery
from Cattery import Meow, Siamese, Calico
from Cattery.Meow import Context, MSUtils
import Cattery.Calico.Flagger as F
print("Flagger PurrPipe:", F.PurrPipe)
from Cattery.Calico.OMS.StefCal import DataTiler
t = DataTiler.DataTiler.__new__(DataTiler.DataTiler)
t.tiling_slice = [slice(None), numpy.newaxis, slice(None)]
out = t.tile_subshape(numpy.zeros((4, 6)))
assert out.shape == (4, 1, 6), out.shape
import os
from Timba.Apps import meqserver  # noqa: sets up octopython
from Timba.meqkernel import _import_script_or_module
path = os.path.join(os.path.dirname(Cattery.Calico.OMS.StefCal.__file__), "StefCal.py")
mod = _import_script_or_module(path)
assert mod is not None and hasattr(mod, "StefCalNode"), "StefCalNode not found in loaded module"
print("cattery: Purr-optional, DataTiler, StefCal pynode load OK")
PY
# Same again as if Purr were retired: Cattery itself must not pull in past/imp
# (with Purr installed, Purr/Render.py imports past before failing on PyQt4).
python3 - <<'PY'
import sys, os
sys.modules["Purr"] = None          # behave as if Purr is not installed
import Cattery
from Cattery import Meow, Siamese, Calico
import Cattery.Calico.Flagger
from Timba.Apps import meqserver
from Timba.meqkernel import _import_script_or_module
_import_script_or_module(os.path.join(os.path.dirname(Cattery.__file__), "Calico/OMS/StefCal/StefCal.py"))
bad = [m for m in ("past", "imp") if m in sys.modules]
assert not bad, "Cattery imports %s without Purr" % bad
print("cattery without Purr: no past/imp OK")
PY
# Calico Flagger, baseline selection (numpy.bool was removed in numpy 1.24):
# flag one baseline and check exactly its rows become fully flagged.
[ -n "${MS:-}" ] || { echo "no MS given (KTEST_MS), skipping Flagger"; exit 0; }
python3 - <<'PY'
import os, numpy as np
from casacore import tables
from Cattery.Calico.Flagger import Flagger
ms = os.environ["MS"]
t = tables.table(ms, ack=False)
a1, a2 = t.getcol("ANTENNA1"), t.getcol("ANTENNA2")
cross = np.where(a1 != a2)[0]
p, q = int(a1[cross[0]]), int(a2[cross[0]])
before = t.getcol("FLAG"); t.close()
f = Flagger(ms)
f.flag(1, baselines=[(p, q)], purr=False)
f.close()
t = tables.table(ms, ack=False); after = t.getcol("FLAG"); t.close()
sel = ((a1 == p) & (a2 == q)) | ((a1 == q) & (a2 == p))
assert after[sel].all(), "baseline %d-%d not fully flagged" % (p, q)
assert (after[~sel] == before[~sel]).all(), "other baselines changed"
print("cattery Flagger baseline %d-%d: %d rows flagged OK" % (p, q, sel.sum()))
PY
