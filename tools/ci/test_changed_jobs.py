import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from changed_jobs import (
    CLIENT,
    JOBS,
    RUST_CHECKS,
    changed_paths,
    jobs_for_event,
    jobs_for_paths,
    main,
    rust_checks_for_paths,
)


class ChangedJobsTests(unittest.TestCase):
    def test_docs_only_keep_the_always_on_contracts_gate(self):
        self.assertEqual(jobs_for_paths(['docs/TESTING.md', 'README.md']), set())
        self.assertEqual(rust_checks_for_paths(['docs/TESTING.md', 'README.md']), [])

    def test_backend_is_separate_from_rust_and_packaging(self):
        self.assertEqual(jobs_for_paths(['backend/internal/store/store.go']), {'backend'})
        self.assertEqual(rust_checks_for_paths(['backend/internal/store/store.go']), [])

    def test_native_and_hooks_select_mac_ffi_and_targeted_crates(self):
        self.assertTrue(
            {'native', 'pty_pkg', 'terminal_pkg', 'example_linux', 'example_macos', 'ssh', 'zmodem', 'windows'}
            <= jobs_for_paths(['native/core/src/lib.rs'])
        )
        self.assertEqual(rust_checks_for_paths(['native/core/src/lib.rs']), ['core'])
        self.assertEqual(rust_checks_for_paths(['native/completion_core/src/lib.rs']), ['core', 'completion'])
        self.assertEqual(rust_checks_for_paths(['native/vendor/zmodem2/src/lib.rs']), ['core', 'zmodem'])
        self.assertEqual(
            rust_checks_for_paths(['native/vendor/par-term-emu-core-rust/src/lib.rs']),
            ['core', 'terminal'],
        )
        self.assertTrue(
            {'native', 'pty_pkg', 'terminal_pkg', 'macos_native', 'example_linux', 'example_macos'}
            <= jobs_for_paths(['packages/ianvs_pty/hook/build.dart'])
        )
        self.assertIn('macos_native', jobs_for_paths(['packages/ianvs_terminal_core/native/core/Cargo.lock']))

    def test_platform_only_changes_do_not_build_the_other_app(self):
        self.assertEqual(jobs_for_paths(['example/ios/Runner/Info.plist']), {'ios'})
        self.assertEqual(jobs_for_paths(['example/macos/Runner/AppDelegate.swift']), {'macos'})

    def test_ordinary_example_dart_runs_only_linux_without_macos_packages_or_ios(self):
        for path in (
            'example/lib/app.dart',
            'example/test/support/fake.dart',
            'example/lib/startup/production_app_startup.dart',
        ):
            self.assertEqual(jobs_for_paths([path]), {'example_linux'})
        self.assertEqual(
            jobs_for_paths(['pubspec.lock']),
            {'example_linux', 'example_macos', 'pty_pkg', 'terminal_pkg'},
        )
        self.assertEqual(
            jobs_for_paths(['example/integration_test/ios_oauth_first_startup_acceptance_test.dart']),
            {'example_linux', 'ios'},
        )
        self.assertEqual(
            jobs_for_paths(['example/test/recording/sampled_native_roundtrip_test.dart']),
            {'example_linux', 'example_macos'},
        )

    def test_pr_visual_tiers(self):
        ordinary = jobs_for_event(['example/lib/features/ai/terminal_ai_workspace_mobile.dart'], {})
        self.assertEqual(ordinary, {'example_linux'})
        self.assertEqual(
            jobs_for_event(['example/lib/ui/foundation/app_theme.dart'], {}),
            {'example_linux', 'visual_smoke'},
        )
        self.assertEqual(
            jobs_for_event(['example/test/design/visual_golden_comparator.dart'], {}),
            {'example_linux', 'visual_smoke'},
        )
        for path in (
            'packages/ianvs_terminal/lib/src/terminal/render_terminal_viewport.dart',
            'packages/ianvs_terminal_core/lib/src/terminal/render_terminal_viewport.dart',
        ):
            self.assertEqual(
                jobs_for_event([path], {}),
                {'example_linux', 'terminal_pkg', 'visual_smoke'},
            )
        self.assertEqual(jobs_for_event(None, {}), JOBS)

    def test_pty_zmodem_and_windows_routes(self):
        for path in ('native/core/src/pty.rs', 'native/core/src/zmodem.rs',
                     'native/vendor/zmodem2/src/lib.rs'):
            self.assertTrue({'zmodem', 'windows'} <= jobs_for_paths([path]))
        self.assertEqual(jobs_for_paths(['example/windows/runner/main.cpp']), {'windows'})
        self.assertIn('ssh', jobs_for_paths(['native/core/src/ssh_config.rs']))

    def test_labels_override_docs_only_and_removed_labels_restore_routing(self):
        def event(*names):
            return {'pull_request': {'labels': [{'name': name} for name in names]}}
        self.assertEqual(jobs_for_event(['docs/a.md'], event('ci:full')), JOBS)
        self.assertEqual(jobs_for_event(['docs/a.md'], event('ci:ios')), {'ios'})
        self.assertEqual(jobs_for_event(['docs/a.md'], event('ci:release')), {'macos', 'apple_full'})
        self.assertEqual(jobs_for_event(['docs/a.md'], event()), set())

    def test_workflows_tools_and_unknown_paths_expand_to_full_coverage(self):
        for path in ('.github/workflows/verify.yml', 'tools/ci/changed_jobs.py',
                     'Makefile', 'new_module/config.json'):
            with self.subTest(path=path):
                self.assertEqual(jobs_for_paths([path]), JOBS)
                self.assertEqual(rust_checks_for_paths([path]), list(RUST_CHECKS))

    def test_manual_and_first_push_run_every_gate(self):
        self.assertIsNone(changed_paths('workflow_dispatch', {}))
        self.assertIsNone(changed_paths('push', {'before': '0' * 40}))

    def test_missing_base_runs_every_gate(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            event = root / 'event.json'
            event.write_text(json.dumps({'before': 'old', 'after': 'new'}))
            env = {'GITHUB_EVENT_NAME': 'push', 'GITHUB_EVENT_PATH': str(event),
                   'GITHUB_OUTPUT': str(root / 'output'),
                   'GITHUB_STEP_SUMMARY': str(root / 'summary')}
            with patch.dict(os.environ, env), patch('changed_jobs.subprocess.check_output',
                    side_effect=subprocess.CalledProcessError(128, 'git')):
                main()
            expected = {f'{job}=true' for job in JOBS} | {
                f'rust_checks={json.dumps(list(RUST_CHECKS))}',
                'terminal_shards=["pty", "terminal"]',
            }
            self.assertEqual(set((root / 'output').read_text().splitlines()), expected)

    def test_diff_includes_deletions_and_both_sides_of_renames(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            def git(*args):
                return subprocess.check_output(['git', '-C', str(root), *args], text=True).strip()
            git('init', '-q')
            git('config', 'user.name', 'CI fixture')
            git('config', 'user.email', 'ci@example.invalid')
            (root / 'example').mkdir()
            (root / 'example/old.dart').write_text('old')
            git('add', '.')
            git('commit', '-qm', 'base')
            base = git('rev-parse', 'HEAD')
            (root / 'docs').mkdir()
            (root / 'example/old.dart').rename(root / 'docs/moved.md')
            git('add', '-A')
            git('commit', '-qm', 'rename')
            real_check_output = subprocess.check_output
            def in_repository(args, **kwargs):
                return real_check_output(args, cwd=root, **kwargs)
            with patch('changed_jobs.subprocess.check_output', side_effect=in_repository):
                paths = changed_paths('push', {'before': base, 'after': 'HEAD'})
            self.assertEqual(set(paths), {'example/old.dart', 'docs/moved.md'})
            self.assertEqual(jobs_for_paths(paths), CLIENT)


if __name__ == '__main__':
    unittest.main()
