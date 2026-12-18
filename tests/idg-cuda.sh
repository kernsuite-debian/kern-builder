# idg-cuda: drop-in swap test. Needs the idg-cuda debs in /cuda.
#   1. wsclean from the PPA (pulls in CPU idg), then idg-cuda over it:
#      libidg-api0 must be replaced and wsclean must stay installed.
#   2. the wsclean test (std + IDG cpu mode + beam) must still pass.
#   3. IDG gpu mode: with no GPU it must fail cleanly ("no CUDA device"),
#      not crash; with a GPU (GPU=1, docker --gpus all) gpu and hybrid mode
#      must find the source at the right pixel like the CPU gridders.
if [ "${GPU:-0}" = 1 ]; then
    # docker --gpus mounts the host driver's libcuda.so.1; stand in for the
    # host's driver package so apt doesn't install a second, mismatched one.
    apt-get install -y -qq --no-install-recommends equivs >/dev/null
    printf 'Package: host-nvidia-driver\nProvides: libcuda.so.1 (= 595.84), libcuda1 (= 595.84), libnvidia-ml.so.1 (= 595.84), libnvidia-ml1 (= 595.84), libnvidia-compute, libcuda-12.4-1\n' > host.ctl
    equivs-build host.ctl >/dev/null && apt-get install -y -qq ./host-nvidia-driver_*.deb >/dev/null
fi
hold_driver() { [ "${GPU:-0}" = 1 ] || return 0; dpkg -s host-nvidia-driver | grep -q "ok installed"; ! dpkg -l "libnvidia-compute-*" 2>/dev/null | grep -q "^ii"; }
apt-get install -y -qq --no-install-recommends wsclean >/dev/null
dpkg -s libidg-api0 | grep -q '^Status: install ok installed'
apt-get install -y --no-install-recommends /cuda/*.deb
! dpkg -s libidg-api0 2>/dev/null | grep -q '^Status: install ok installed'
hold_driver || { echo "apt replaced the host driver stand-in"; exit 1; }
dpkg -s wsclean libidg-api0-cuda | grep '^Package\|^Status'
ldd /usr/lib/libidg-api.so.1 | grep -E 'idg-cuda|libcuda'
ldd /usr/lib/libidg-api.so.1 /usr/lib/libidg-cuda.so.0 | { ! grep 'not found'; }

bash -e /tests/wsclean.sh

cd /tmp
clean="-size 256 256 -scale 5asec -data-column DATA -niter 1000 -mgain 0.8 -auto-threshold 3 -no-update-model-required"
if [ "${GPU:-0}" = 1 ]; then
    nvidia-smi -L
    for mode in gpu hybrid; do
        wsclean $clean -gridder idg -idg-mode $mode -name $mode sim.MS_p0 > $mode.log 2>&1 || { tail -30 $mode.log; exit 1; }
    done
    python3 - <<'PY'
import numpy as np
from astropy.io import fits
for name in ["gpu-image.fits", "hybrid-image.fits"]:
    d = fits.getdata(name).squeeze()
    y, x = np.unravel_index(np.nanargmax(d), d.shape)
    print(f"{name:17s} peak {d[y, x]:.3f} Jy at (y,x)=({y},{x})")
    assert (y, x) == (100, 150) and 0.9 < d[y, x] < 1.1, name + ": wrong image"
PY
    cp -a gpu-image.fits hybrid-image.fits /out/ 2>/dev/null || true
else
    if wsclean $clean -gridder idg -idg-mode gpu -name gpu sim.MS_p0 > gpu.log 2>&1; then
        echo "gpu mode ran without a GPU?"; exit 1
    fi
    tail -3 gpu.log
    grep -qiE 'cuda|no device|CUDA_ERROR' gpu.log
    ! grep -qiE 'segmentation|undefined symbol|cannot open shared' gpu.log
    echo "no GPU here: gpu mode failed cleanly, as expected"
fi
echo "idg-cuda OK"
