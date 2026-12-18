# katversion: imports, reports its own version, and computes a package's
# version from its PKG-INFO (what it does at build time for the kat stack).
mkdir -p /tmp/kv/demo && cd /tmp/kv
printf 'Metadata-Version: 1.1\nName: demo\nVersion: 2.5.1\n' > PKG-INFO
python3 - <<'PY'
import katversion
print("katversion", katversion.__version__)
assert katversion.__version__.startswith("1.3"), katversion.__version__
v = katversion.get_version("/tmp/kv")
print("demo version:", v)
assert v == "2.5.1", v
print("katversion OK")
PY
