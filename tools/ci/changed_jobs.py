"""Select expensive jobs from a complete git diff; unknown paths run all jobs."""

import json
import os
import subprocess
from pathlib import Path

JOBS = frozenset(('flutter', 'native', 'backend', 'macos', 'ios',
                  'ssh', 'zmodem', 'windows', 'macos_native', 'full', 'visual_smoke'))
CLIENT = frozenset(('flutter',))


def jobs_for_paths(paths):
    selected = set()
    for path in paths:
        if path.startswith(('example/lib/ui/', 'example/lib/features/terminal/',
                            'example/lib/features/shell/', 'example/lib/features/layout/',
                            'example/lib/features/terminal_composer/', 'example/assets/',
                            'example/test/design/', 'packages/ianvs_terminal/lib/src/terminal/',
                            'packages/ianvs_terminal/lib/src/composer/',
                            'packages/ianvs_terminal_core/lib/src/terminal/',
                            'packages/ianvs_terminal_core/lib/src/composer/',
                            'packages/ianvs_terminal_core/lib/src/embed/')) or path in (
                                'example/pubspec.yaml', 'packages/ianvs_terminal/lib/composer_theme.dart',
                                'packages/ianvs_terminal/lib/ianvs_terminal.dart'):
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
            selected.add('flutter')
            if path.startswith('native/') or '/native/' in path or '/hook/' in path:
                selected.add('native')
            # Shared ABI, shell and build changes affect both native clients.
            if any(part in path for part in ('/platform/', '/ffi', '/hook/', 'Cargo.',
                                             'build.rs', 'ianvs_core.h', '_abi_', '/composer',
                                             '/completion', '/shell_bootstrap')):
                selected.add('macos_native')
            if any(part in path for part in ('/ssh', '/session', '/pty', '/runtime_',
                                             '/host_request', '/model', '/ffi', '/platform/', 'Cargo.', 'build.rs', '/lib.rs')):
                selected.add('ssh')
            if any(part in path for part in ('zmodem', '/pty', '/session', '/runtime_',
                                             '/host_request', '/model', '/ffi', '/platform/', 'Cargo.', 'build.rs', '/lib.rs')):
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
            selected.add('flutter')
            if any(part in path for part in ('/startup/', 'oauth', '/auth/', '_auth_', '_startup_',
                                             '/session_bootstrap', '/test/support/')):
                selected.add('ios')
        else:
            selected.update(JOBS)  # Unknown tooling/modules fail open to full coverage.
    return selected


def jobs_for_event(paths, event):
    selected = set(JOBS if paths is None else jobs_for_paths(paths))
    labels = {label['name'] for label in event.get('pull_request', {}).get('labels', [])}
    if 'ci:full' in labels:
        selected.update(JOBS)
    if 'ci:ios' in labels:
        selected.add('ios')
    if 'ci:release' in labels:
        selected.add('macos')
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
    selected = set(JOBS) if os.environ.get("VERIFY_FULL_MATRIX") == "1" else jobs_for_event(paths, event)
    output = ''.join(f'{job}={str(job in selected).lower()}\n' for job in sorted(JOBS))
    with open(os.environ['GITHUB_OUTPUT'], 'a') as stream:
        stream.write(output)
    print(output, end='')
    with open(os.environ['GITHUB_STEP_SUMMARY'], 'a') as stream:
        stream.write('Linux Dart formatting, analysis and repository contracts always run.\n\n')
        stream.write('Selected jobs: ' + (', '.join(sorted(selected)) or 'always-on suites only') + '\n')
        if paths is None:
            stream.write('Manual run or unavailable diff: all platform gates enabled.\n')


if __name__ == '__main__':
    main()
