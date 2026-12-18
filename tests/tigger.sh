# tigger: start the real viewer under Xvfb with a FITS image and a sky model
# (the sky model is drawn, which is where tigger-lsm's old past imports bit),
# then stop it (its Ctrl+C handler never runs inside the Qt loop, so TERM). Qt prints slot exceptions without exiting, so fail on any
# traceback in the output, not just on the exit status.
command -v tigger
apt-get install -y -qq --no-install-recommends xvfb xauth >/dev/null
cd /tmp && cp /tests/data/tigger/* .
export XDG_RUNTIME_DIR=/tmp/xdg; mkdir -p -m 700 $XDG_RUNTIME_DIR
export PYTHONUNBUFFERED=1
xvfb-run -a -s "-screen 0 1920x1200x24" bash -c '
    tigger star_model_image.fits cat.gaul > tigger.out 2>&1 & pid=$!
    sleep 25
    kill -0 $pid || { cat tigger.out; echo "tigger exited early"; exit 1; }
    kill -TERM $pid; wait $pid || true
    true'
cat tigger.out
grep -q "Welcome to Tigger" tigger.out
! grep -qi "traceback\|error loading" tigger.out
python3 -c "
import Tigger, TigGUI, sys
from Tigger.Models.Formats import ModelHTML
assert 'past' not in sys.modules and 'imp' not in sys.modules
print('tigger viewer OK')"
