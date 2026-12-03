#!/usr/bin/env bash
# Preserve the existing PTY and terminal package commands in the PR lane.
# Clean ABI generation, standalone distribution, goldens and benchmarks run
# in the separate full lane, so a cold build cannot consume the PR timeout.
set -euo pipefail
cd "$(dirname "$0")/../.."
root="$PWD"
./tools/build_core.sh
(cd "$root/packages/ianvs_pty" && dart test)
(cd "$root/packages/ianvs_terminal" && flutter test)
