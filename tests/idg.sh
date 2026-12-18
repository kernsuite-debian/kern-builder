# idg (KERN-11): the shared libraries carry SONAMEs, and python3-idg works
# without idg-dev (it loads the versioned libraries) and can create the CPU
# proxy that wsclean's -gridder idg -idg-mode cpu uses.
for l in libidg.so.0 libidg-api.so.1 libidg-common.so.0 libidg-cpu.so.0 libidg-fft.so.0; do
    ldconfig -p | grep -q "$l " || { echo "missing $l"; exit 1; }
done
if dpkg -s idg-dev >/dev/null 2>&1; then apt-get remove -y -qq idg-dev >/dev/null; fi
python3 - <<'PY'
import idg, idg.CPU
p = idg.CPU.Optimized()
print("idg CPU proxy:", type(p).__name__)
print("idg OK")
PY
