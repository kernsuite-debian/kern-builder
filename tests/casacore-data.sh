# casacore-data: the measures tables casacore looks for are present and non-empty.
d=/usr/share/casacore/data
for t in geodetic/Observatories geodetic/IGRF ephemerides/DE405 ephemerides/Lines; do
    test -s "$d/$t/table.dat" || { echo "missing $d/$t"; exit 1; }
done
echo "measures tables OK"
