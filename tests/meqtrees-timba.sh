# meqtrees-timba: Python bindings import, the C++ extension (octopython) loads,
# and numpy arrays convert through DataConv.cc (the numpy C-API path).
python3 - <<'EOF'
import numpy as np
import Timba
from Timba import dmi, octopussy
from Timba.Apps import meqserver
from Timba.TDL import Meq
a = np.arange(12, dtype=np.complex128).reshape(3, 4)
rec = dmi.record(x=a)
assert np.allclose(rec.x, a), "numpy round-trip through dmi failed"
print("timba import + numpy round-trip OK")
EOF
command -v meqtree-pipeliner.py
