#!/usr/bin/env bash
# Preserve the existing PTY and terminal package commands in the PR lane.
# Clean ABI generation, standalone distribution, goldens and benchmarks run
# in the separate full lane, so a cold build cannot consume the PR timeout.
set -euo pipefail
cd "$(dirname "$0")/../.."
root="$PWD"
timer="$root/tools/ci/time_command.py"
python3 "$timer" 'PR native debug build' -- ./tools/build_core.sh
if [[ -z "${TERMINAL_FAST_SHARD:-}" || "$TERMINAL_FAST_SHARD" == pty ]]; then
  (cd "$root/packages/ianvs_pty" && python3 "$timer" 'PR PTY tests' -- dart test)
fi
if [[ "${TERMINAL_FAST_SHARD:-}" == pty ]]; then
  exit 0
fi
cd "$root/packages/ianvs_terminal"
if [[ -z "${TERMINAL_FAST_SHARD:-}" || "$TERMINAL_FAST_SHARD" == terminal ]]; then
  python3 "$timer" 'PR terminal tests' -- flutter test
else
  python3 "$timer" "PR terminal tests shard $TERMINAL_FAST_SHARD" -- \
    python3 "$root/tools/ci/run_terminal_shard.py" "$TERMINAL_FAST_SHARD"
fi
