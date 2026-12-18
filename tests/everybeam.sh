# everybeam (KERN-11): every library resolves its dependencies, the bundled
# ska-sdp-func is compiled in (no separate libska_sdp_func), the beam data is
# installed, and the Python module imports from dist-packages on Python 3.14.
# The MeerKAT beam itself (C++ only) is exercised by the wsclean test.
for l in /usr/lib/libeverybeam*.so; do
    if ldd "$l" | grep -q 'not found'; then echo "unresolved libs in $l"; ldd "$l"; exit 1; fi
    if ldd "$l" | grep -q ska_sdp_func; then echo "$l links a separate ska-sdp-func"; exit 1; fi
done
test -f /usr/share/everybeam/oskar.h5
python3 - <<'PY'
import everybeam as eb
print("everybeam module:", eb.__file__)
assert "dist-packages" in eb.__file__
print("everybeam OK")
PY
