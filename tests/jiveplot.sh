# jiveplot: jplotter scripted on the test MS (needs KTEST_MS): amplitude vs
# channel of the autocorrelations to PNG + PostScript (kept in /out for a
# look), and the selection written out as a table must hold exactly the
# autocorrelations. Note: give file names an extension; jplotter reads a
# trailing "/word" as a PGPLOT device type.
[ -n "${MS:-}" ] || { echo "jiveplot needs KTEST_MS"; exit 1; }
cd /tmp
jplotter -v
timeout 300 jplotter -c "file /out/ampchan.png" -c "ms $MS" -c "pt ampchan" \
    -c "bl auto" -c "fq */p" -c "avt vector" -c "pl" -c "save /out/ampchan.ps" \
    -c "write /tmp/autos.tab" | tr '\r' '\n' | grep -v '^Progress\|^ *$' | tail -20
python3 - <<'PY'
import os, struct, zlib
import numpy as np
import casacore.tables as pt

ms = pt.table(os.environ["MS"], ack=False)
nant = len(set(ms.getcol("ANTENNA1")) | set(ms.getcol("ANTENNA2")))   # in the data
want = ms.query("ANTENNA1 == ANTENNA2").nrows()
t = pt.table("/tmp/autos.tab", ack=False)
a1, a2 = t.getcol("ANTENNA1"), t.getcol("ANTENNA2")
print(f"MS rows {ms.nrows()}, antennas {nant}; selection written: {t.nrows()} rows, autos in MS: {want}")
assert t.nrows() == want > 0 and (a1 == a2).all() and len(set(a1)) == nant

ps = open("/out/ampchan.ps", "rb").read()
assert ps.startswith(b"%!PS") and len(ps) > 10000
data = open("/out/ampchan.png", "rb").read()
assert data[:8] == b"\x89PNG\r\n\x1a\n"
w, h = struct.unpack(">II", data[16:24])
print(f"ampchan.png {w}x{h}, ampchan.ps {len(ps)} bytes")
assert w >= 640 and h >= 480 and len(data) > 20000
print("jiveplot OK")
PY
