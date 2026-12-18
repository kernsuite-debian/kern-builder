# casacore: the C++ libraries + tools load and can read a real MS.
# taql exits 0 even on a parse error, so check its output, not its exit code.
taql --version
if [ -n "${MS:-}" ]; then
    showtableinfo in="$MS" | head -12
    out=$(taql "select from $MS" 2>&1); echo "$out"
    echo "$out" | grep -qE 'select result of [1-9][0-9]* rows' || { echo "taql row select failed"; exit 1; }
    out=$(taql "select distinct ANTENNA1 from $MS" 2>&1); echo "$out" | head -3
    echo "$out" | grep -q 'Error in TaQL' && { echo "taql distinct failed"; exit 1; }
    out=$(taql "calc sum([select nelements(DATA) from $MS])" 2>&1); echo "$out"
    echo "$out" | grep -qE '^[1-9][0-9]*$' || { echo "taql calc over DATA failed"; exit 1; }
else
    echo "no MS given (KTEST_MS), library load only"
fi
