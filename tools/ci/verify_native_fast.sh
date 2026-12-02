#!/usr/bin/env bash
# Portable static/library checks; the full macOS suite retains integration/ABI tests.
set -euo pipefail
cd "$(dirname "$0")/../.."
root="$PWD"
case "${NATIVE_FAST_CHECK:?NATIVE_FAST_CHECK is required}" in
  core) crate=native/core ;;
  completion) crate=native/completion_core ;;
  terminal|zmodem|backend) crate= ;;
  *) echo "Unknown native fast check" >&2; exit 64 ;;
esac
if [ -n "$crate" ]; then
  (
    cd "$root/$crate"
    cargo fmt --check
    cargo clippy --locked --all-targets -- -D warnings
    cargo test --locked --lib -- --test-threads=1
  )
fi
if [ "$NATIVE_FAST_CHECK" = terminal ]; then (
  cd "$root/native/vendor/par-term-emu-core-rust"
  cargo fmt --check
  cargo clippy --locked --all-targets -- -D warnings -A clippy::uninlined_format_args
  cargo test --locked --lib -- --test-threads=1
); fi
if [ "$NATIVE_FAST_CHECK" = zmodem ]; then (
  cd "$root/native/vendor/zmodem2"
  cargo fmt --check
  cargo clippy --locked --all-targets --all-features -- -D warnings
  cargo check --locked --no-default-features --lib --target thumbv7em-none-eabihf
  cargo test --locked --all-features --lib
  cargo test --locked --no-default-features --lib
); fi
if [ "$NATIVE_FAST_CHECK" = backend ]; then (
  cd "$root/backend"
  test -z "$(gofmt -l .)"
  go vet ./...
  go test -race ./...
); fi
