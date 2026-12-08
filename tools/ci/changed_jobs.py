"""Select affected CI jobs and Rust crate shards from a complete git diff."""

import json
import os
import subprocess
from pathlib import Path

RUST_CHECKS = ('core', 'completion', 'terminal', 'zmodem')
JOBS = frozenset((
    'apple_full',
    'backend',
    'example_linux',
    'example_macos',
    'full',
    'ios',
    'macos',
    'macos_native',
    'native',
    'pty_pkg',
    'ssh',
    'terminal_pkg',
    'visual_smoke',
    'windows',
    'zmodem',
))
CLIENT = frozenset(('example_linux',))

_VISUAL_SMOKE_PREFIXES = (
    'example/lib/ui/',
    'example/lib/features/terminal/',
    'example/lib/features/shell/',
    'example/lib/features/layout/',
    'example/lib/features/terminal_composer/',
    'example/assets/',
    'example/test/design/',
    'packages/ianvs_terminal/lib/src/terminal/',
    'packages/ianvs_terminal/lib/src/composer/',
    'packages/ianvs_terminal_core/lib/src/terminal/',
    'packages/ianvs_terminal_core/lib/src/composer/',
    'packages/ianvs_terminal_core/lib/src/embed/',
)
_VISUAL_SMOKE_FILES = frozenset((
    'example/pubspec.yaml',
    'packages/ianvs_terminal/lib/composer_theme.dart',
    'packages/ianvs_terminal/lib/ianvs_terminal.dart',
))
_EXAMPLE_MACOS_PREFIXES = (
    'example/lib/features/ai/acp/',
    'example/lib/features/recording/',
    'example/lib/features/pty/',
    'example/test/recording/',
)
_EXAMPLE_MACOS_FILES = frozenset((
    'example/test/ai/acp_runtime_connection_test.dart',
    'example/test/ai/codex_acp_backend_connection_test.dart',
    'example/test/app/macos_app_identity_test.dart',
    'example/test/pty/ios_sandbox_shell_backend_test.dart',
))


def rust_checks_for_paths(paths):
    """Return sorted Rust Linux fast-check crates needed for the given paths."""
    if paths is None:
        return list(RUST_CHECKS)
    checks = set()
    for path in paths:
        if path.startswith(('docs/', 'test/', '.agents/', '.codex/')) or path in (
            'README.md', 'README.zh-CN.md', 'CHANGELOG.md', 'LICENSE', 'AGENTS.md',
        ):
            continue
        if path.startswith(('backend/', 'example/', 'tools/ssh_e2e/',
                            'tools/zmodem_e2e/', 'tools/release/', 'ios/', 'windows/')) or path in (
            'pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml',
        ):
            continue
        if path.startswith(('native/', 'packages/')):
            if not (path.startswith('native/') or '/native/' in path or '/hook/' in path):
                continue
            if 'completion_core' in path:
                checks.update(('completion', 'core'))
            elif 'par-term-emu-core-rust' in path:
                checks.update(('terminal', 'core'))
            elif 'zmodem2' in path:
                checks.update(('zmodem', 'core'))
            elif path.startswith('native/core/') or '/native/core/' in path or '/hook/' in path:
                checks.add('core')
            else:
                checks.update(RUST_CHECKS)
        else:
            checks.update(RUST_CHECKS)
    return [check for check in RUST_CHECKS if check in checks]


def jobs_for_paths(paths):
    selected = set()
    for path in paths:
        if path.startswith(_VISUAL_SMOKE_PREFIXES) or path in _VISUAL_SMOKE_FILES:
            selected.add('visual_smoke')
        if path.startswith(('docs/', 'test/', '.agents/', '.codex/')) or path in (
            'README.md', 'README.zh-CN.md', 'CHANGELOG.md', 'LICENSE', 'AGENTS.md',
        ):
            continue  # Linux Dart contracts remain always-on.
        if path.startswith('backend/'):
            selected.add('backend')
        elif path.startswith(('example/macos/', 'tools/release/')):
            selected.add('macos')
        elif path.startswith(('example/ios/', 'ios/')):
            selected.add('ios')
        elif path.startswith(('example/windows/', 'windows/')):
            selected.add('windows')
        elif path.startswith(('native/', 'packages/')):
            selected.update(('example_linux', 'terminal_pkg'))
            if path.startswith(('native/', 'packages/ianvs_pty/', 'packages/ianvs_terminal_core/native/')):
                selected.update(('pty_pkg', 'example_macos'))
            if path.startswith('native/') or '/native/' in path or '/hook/' in path:
                selected.add('native')
            # Shared ABI, shell and build changes affect both native clients.
            if any(part in path for part in ('/platform/', '/ffi', '/hook/', 'Cargo.',
                                             'build.rs', 'ianvs_core.h', '_abi_', '/composer',
                                             '/completion', '/shell_bootstrap')):
                selected.add('macos_native')
            if any(part in path for part in ('/ssh', '/session', '/pty', '/runtime_',
                                             '/host_request', '/model', '/ffi', '/platform/',
                                             'Cargo.', 'build.rs', '/lib.rs')):
                selected.add('ssh')
            if any(part in path for part in ('zmodem', '/pty', '/session', '/runtime_',
                                             '/host_request', '/model', '/ffi', '/platform/',
                                             'Cargo.', 'build.rs', '/lib.rs')):
                selected.update(('zmodem', 'windows'))
            if '/platform/macos' in path:
                selected.add('macos')
            if 'ios' in path:
                selected.add('ios')
        elif path.startswith('tools/ssh_e2e/'):
            selected.add('ssh')
        elif path.startswith('tools/zmodem_e2e/'):
            selected.update(('zmodem', 'windows'))
        elif path.startswith('example/') or path in (
            'pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml',
        ):
            selected.add('example_linux')
            if path in ('pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml'):
                selected.update(('pty_pkg', 'terminal_pkg', 'example_macos'))
            if path.startswith(_EXAMPLE_MACOS_PREFIXES) or path in _EXAMPLE_MACOS_FILES:
                selected.add('example_macos')
            if path.startswith(('example/integration_test/ios_', 'example/integration_test/compact_mobile_')):
                selected.add('ios')
            elif path.startswith('example/integration_test/'):
                selected.add('macos')
        else:
            selected.update(JOBS)  # Unknown tooling/modules fail open to full coverage.
    return selected


def selection_for_event(paths, event):
    selected = set(JOBS if paths is None else jobs_for_paths(paths))
    rust_checks = list(RUST_CHECKS) if paths is None else rust_checks_for_paths(paths)
    labels = {label['name'] for label in event.get('pull_request', {}).get('labels', [])}
    if 'ci:full' in labels:
        selected.update(JOBS)
        rust_checks = list(RUST_CHECKS)
    if 'ci:ios' in labels:
        selected.add('ios')
    if 'ci:release' in labels:
        selected.update(('macos', 'apple_full'))
    if 'full' in selected:
        selected.add('apple_full')
        rust_checks = list(RUST_CHECKS)
    elif 'native' in selected and not rust_checks:
        rust_checks = list(RUST_CHECKS)
    return selected, rust_checks


def jobs_for_event(paths, event):
    selected, _ = selection_for_event(paths, event)
    return selected


def changed_paths(event_name, event):
    if event_name == 'pull_request':
        base = event['pull_request']['base']['sha']
        head = event['pull_request']['head']['sha']
        base = subprocess.check_output(
            ['git', 'merge-base', base, head], text=True,
        ).strip()
    elif event_name == 'push' and event.get('before', '').strip('0'):
        base, head = event['before'], event['after']
    else:
        return None
    result = subprocess.check_output(
        ['git', 'diff', '--name-only', '--no-renames', '-z', base, head],
    )
    return result.decode('utf-8', errors='surrogateescape').split('\0')[:-1]


def main():
    event = json.loads(Path(os.environ['GITHUB_EVENT_PATH']).read_text())
    try:
        paths = changed_paths(os.environ['GITHUB_EVENT_NAME'], event)
    except (KeyError, subprocess.CalledProcessError):
        # Missing bases (e.g. force pushes) expand coverage rather than narrow it.
        paths = None
    if os.environ.get('VERIFY_FULL_MATRIX') == '1':
        selected, rust_checks = set(JOBS), list(RUST_CHECKS)
    else:
        selected, rust_checks = selection_for_event(paths, event)
    output = ''.join(f'{job}={str(job in selected).lower()}\n' for job in sorted(JOBS))
    terminal_shards = [s for s, flag in (('pty', 'pty_pkg'), ('terminal', 'terminal_pkg')) if flag in selected]
    output += f'rust_checks={json.dumps(rust_checks)}\n'
    output += f'terminal_shards={json.dumps(terminal_shards)}\n'
    with open(os.environ['GITHUB_OUTPUT'], 'a') as stream:
        stream.write(output)
    print(output, end='')
    with open(os.environ['GITHUB_STEP_SUMMARY'], 'a') as stream:
        stream.write('Linux Dart formatting, analysis and repository contracts always run.\n\n')
        stream.write('Selected jobs: ' + (', '.join(sorted(selected)) or 'always-on suites only') + '\n')
        if rust_checks:
            stream.write('Selected Rust crates: ' + ', '.join(rust_checks) + '\n')
        if paths is None:
            stream.write('Manual run or unavailable diff: all platform gates enabled.\n')


if __name__ == '__main__':
    main()
