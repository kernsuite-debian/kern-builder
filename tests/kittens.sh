# kittens (KERN-11): the modules other packages use import without Qt;
# the PyQt4-only widgets module is gone.
python3 - <<'PY'
import importlib.util
import Kittens, Kittens.utils, Kittens.config, Kittens.pixmaps
assert importlib.util.find_spec("Kittens.widgets") is None, "Kittens.widgets still installed"
v = Kittens.utils.verbosity(name="kerntest"); v.dprint(0, "verbosity OK")
print("kittens OK")
PY
