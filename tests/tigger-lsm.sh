# tigger-lsm: tigger-convert reads a text sky model and writes Tigger format.
# Before the replace-past-cmp patch this died with "No module named 'imp'".
cd /tmp
tigger-convert -f --format "name ra_d dec_d i" /tests/data/lsm0.txt sky.lsm.html
python3 - <<'PY'
import sys
import Tigger
m = Tigger.load("/tmp/sky.lsm.html")
names = sorted(s.name for s in m.sources)
assert names == ["S0", "S1"], names
assert "past" not in sys.modules and "imp" not in sys.modules, "past/imp still imported"
print("tigger-lsm convert + load OK:", names)
PY
