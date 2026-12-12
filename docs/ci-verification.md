# Verification scope and CI cost

## Pull requests and full verification

The [check mapping and release entry points](ci-pr-nightly.md) describe current
routing. `tools/ci/changed_jobs.py` classifies the tested PR merge against its
base parent after checking both event SHAs. A depth-two checkout provides both
trees. The NUL-delimited diff reports both sides of a move. Missing parents or
unexpected checkout shapes enable all jobs. The full Nightly selector does not
require repository history. Tag preflight still fetches history for versioning.

Ordinary UI changes run the portable Example shards and, on shared rendering
paths, the macOS golden smoke. Explicit full Apple verification includes the
incremental Debug and Release resealing checks and iOS device build.
Local Apple scripts default to full mode. The full design suite runs in
Nightly, manual Nightly and release-tag verification.

## Validation and remaining work

Run the dependency-free policy/script tests with:

```sh
python3 -m unittest discover -s tools/ci -p 'test_*.py' -v
bash -n tools/verify_flutter_terminal.sh
bash -n tools/verify_macos_app.sh
bash -n tools/verify_ios_simulator.sh
```

The script tests execute the real shell entrypoints with toolchain stubs. They
verify test selection, full/Debug build counts and failure propagation; they do
not substitute for native macOS/iOS or Flutter execution. iOS guard placement
also has a source-contract test.

Measure from workflow creation to PR Gate completion. Record the routed jobs,
runner waits, cache restores and the longest dependency chain. Compare fresh PR
events with comparable coverage. An early failure or partial rerun cannot
establish the latency of a passing ordinary PR.
