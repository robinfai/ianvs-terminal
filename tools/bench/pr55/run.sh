#!/usr/bin/env bash
# Run in a clean throwaway checkout on Apple Silicon with both refs available.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
a=62c24244f0a743e095b83119975ea6d9e47e24e9
b=3df6fca23d37d8fa5c597c9a3de4ea154000ef54
out="$(pwd)/build/pr55.ndjson"
mkdir -p build
: > "$out"
for side in a b; do
  ref=$a
  if [[ $side = b ]]; then ref=$b; fi
  path="packages/ianvs_terminal/lib/pr55_$side"
  mkdir "$path"
  git archive "$ref:packages/ianvs_terminal/lib" | tar -x -C "$path"
  git rev-parse "$ref:packages/ianvs_terminal/lib/src/runtime/terminal_runtime_controller.dart"
  cat tools/bench/pr55/replay.dart.in >> "$path/src/runtime/terminal_runtime_controller.dart"
  sed "s/pr55_side/pr55_$side/g" tools/bench/pr55/side.dart.in > "example/integration_test/pr55_$side.dart"
done
cp tools/bench/pr55/host.dart.in example/integration_test/pr55_host.dart
cp tools/bench/pr55/main.dart.in example/integration_test/pr55.dart
cd example
dart analyze integration_test/pr55*.dart
mode=${1:-release}
flutter build macos --"$mode" --target=integration_test/pr55.dart --dart-define="PR55_OUT=$out"
case "$mode" in
  debug) bundle="build/macos/Build/Products/Debug/Trail Development.app" ;;
  release) bundle="build/macos/Build/Products/Release/Trail.app" ;;
  *) exit 64 ;;
esac
exe=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$bundle/Contents/Info.plist")
echo "Launching $bundle/Contents/MacOS/$exe"
"$bundle/Contents/MacOS/$exe"
test "$(wc -l < "$out")" -eq 124
