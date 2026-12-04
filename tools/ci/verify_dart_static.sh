#!/usr/bin/env bash
# Portable checks extracted from verify_flutter_terminal.sh; no native hook tests.
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ci_begin_phase() { echo "CI phase: $1"; }
(
  ci_begin_phase "Dart formatting and analysis"
  cd "$ROOT_DIR"
  # Match the source scope of `make format-check`, including repository tools.
  # Ignored scratch probes and old staged checkouts are not product sources.
  dart format --output=none --set-exit-if-changed \
    example/lib example/test example/integration_test example/test_driver \
    example/test_http example/tool packages test tools
  dart analyze --fatal-infos
)

(
  ci_begin_phase "Repository contract tests"
  cd "$ROOT_DIR"
  dart test test/docs_contract_test.dart
  dart test test/runtime_documentation_contract_test.dart
  dart test \
    test/backend_makefile_contract_test.dart \
    test/terminal_core_publish_contract_test.dart \
    test/apple_build_environment_contract_test.dart \
    test/install_ios_simulator_contract_test.dart \
    test/select_physical_ios_device_test.dart \
    test/openapi_document_test.dart
)

(cd "$ROOT_DIR/packages/ianvs_terminal_core" && flutter analyze --fatal-infos)
