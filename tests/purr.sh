# purr (kern-10): the non-GUI parts work on Python 3.12, and the GUI exits
# cleanly without PyQt4 (which Ubuntu 24.04 does not have).
cd /tmp && mkdir -p purrlog && cd purrlog
python3 -W ignore - <<'PY'
import sys
import Purr, Purr.Pipe, Purr.Render, Purr.Plugins, Purr.LogEntry, Purr.RenderIndex
p = Purr.Pipe.Pipe(".")
p.title("KERN test").comment("pipe write OK")
text = open(p.pipefile).read()
assert "title:0:KERN test" in text and "comment:0:pipe write OK" in text, text
assert not Purr.Plugins.bad_plugins, Purr.Plugins.bad_plugins
assert Purr.Render.numRenderers() >= 3
assert not [m for m in ("past", "imp") if m in sys.modules], "past/imp imported"
print("purr headless OK")
PY
out=$(purr 2>&1) && { echo "purr GUI unexpectedly started"; exit 1; }
echo "$out" | grep -q "needs PyQt4" || { echo "purr GUI did not fail cleanly: $out"; exit 1; }
echo "purr GUI fails cleanly OK"
