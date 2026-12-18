#!/bin/bash
# Runs inside kern-builder:<dist>. Builds binaries from a source package the
# same way Launchpad would (from the .dsc, not the git tree).
#   /src   : dir holding the .dsc + tarballs (read-only)
#   /repo  : local apt repo of debs built earlier in this run (timba -> cattery)
#   /out   : where results go
set -euo pipefail
dsc=$(ls /src/*.dsc | head -1)

# Make previously built KERN debs (e.g. fresh timba) visible to apt.
if ls /repo/*.deb >/dev/null 2>&1; then
    (cd /repo && dpkg-scanpackages -m . > Packages)
    echo "deb [trusted=yes] file:/repo ./" > /etc/apt/sources.list.d/local.list
    printf 'Package: *\nPin: origin ""\nPin-Priority: 1001\n' > /etc/apt/preferences.d/local
fi
apt-get update -qq

cd /tmp
dpkg-source -x "$dsc" build
cd build
mk-build-deps -i -r -t 'apt-get -y --no-install-recommends' debian/control
dpkg-buildpackage -b -us -uc

cd /tmp
cp -v ./*.deb ./*.buildinfo ./*.changes /out/
echo "=== lintian ==="
lintian --info --display-info ./*.changes | tee /out/lintian.txt || true
echo "=== install test ==="
apt-get install -y --no-install-recommends ./*.deb
