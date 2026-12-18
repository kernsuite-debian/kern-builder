# rdbtools: parse a small Redis dump (RDB v6, one string key), the way katdal
# reads MeerKAT telescope-state .rdb files. lzf isn't packaged; rdbtools falls
# back to pure Python, so plain strings must still work.
python3 - <<'PY'
import struct
from rdbtools import RdbParser, RdbCallback
data = b"REDIS0006" + b"\xfe\x00" + b"\x00" + b"\x03foo" + b"\x03bar" + b"\xff" + b"\x00" * 8
open("/tmp/t.rdb", "wb").write(data)
class Collect(RdbCallback):
    def __init__(self):
        super().__init__(string_escape=None); self.d = {}
    def set(self, key, value, expiry, info):
        self.d[key] = value
c = Collect()
RdbParser(c).parse("/tmp/t.rdb")
print("parsed:", c.d)
assert c.d == {b"foo": b"bar"}, c.d
print("rdbtools OK")
PY
