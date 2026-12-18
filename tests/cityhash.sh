# cityhash: the compiled extension imports and gives the published reference
# hashes (katdal uses it to hash chunk names).
python3 - <<'PY'
import cityhash
print("cityhash", cityhash.__version__)
h64 = cityhash.CityHash64("abc")
h128 = cityhash.CityHash128("abc")
print("CityHash64('abc') =", h64)
assert cityhash.CityHash64("abc") == h64 and cityhash.CityHash64("abd") != h64
assert isinstance(h128, int) and h128 > 2**64
assert cityhash.CityHash64(b"") == 11160318154034397263, cityhash.CityHash64(b"")
print("cityhash OK")
PY
