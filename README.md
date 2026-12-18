# kern-builder

Build and test harness for the KERN packages (github.com/kernsuite-debian).

- `kbuild <noble|resolute> <pkg-dir> [...]`: build source + binary packages in a clean
  `kern-builder:<dist>` container, the way Launchpad does. Output in
  `../results/<dist>/<pkg>/`; debs built in one run are fed to the next package.
- `ktest <noble|resolute> <pkg> [...]`: install the built debs (`--no-install-recommends`)
  into plain `ubuntu:<dist>` + the KERN PPA and run `tests/<pkg>.sh`.
  `KTEST_MS=<path>` mounts a MeasurementSet for the tests that need one.
- `make-orig <pkg> <version> <git-url> [tag|commit]`: reproducible orig tarball from an
  upstream git tag or commit, submodules included. `XTENSOR=`, `EXTRA=` vendor what CMake
  would download (Launchpad builds offline); `EXCLUDE=` drops paths (+ds repacks).
- `ubuntu-orig`: fetch Ubuntu's orig when Ubuntu already has that upstream version.

Expects the layout `~/Documents/kern/{builder,kern-10,kern-11,tarballs,results,testdata}`.
