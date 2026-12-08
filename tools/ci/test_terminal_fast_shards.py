"""Check the terminal test partition and keep failure propagation explicit."""
from collections import Counter
from pathlib import Path
import unittest
from unittest.mock import patch
import subprocess

import run_terminal_shard


ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / "packages/ianvs_terminal"


class TerminalFastShardsTests(unittest.TestCase):
    def test_all_terminal_files_run_exactly_once(self):
        expected = Counter(p.relative_to(PACKAGE).as_posix()
                           for p in (PACKAGE / "test").rglob("*_test.dart")
                           if p.is_file())
        actual = Counter()
        for index in range(3):
            files = run_terminal_shard.shard_files(PACKAGE, index)
            self.assertTrue(files)
            actual.update(files)
        self.assertEqual(actual, expected)

    def test_flutter_failure_propagates(self):
        with patch("sys.argv", ["run_terminal_shard.py", "1"]), \
             patch.object(Path, "cwd", return_value=PACKAGE), \
             patch.object(subprocess, "run", return_value=subprocess.CompletedProcess([], 7)) as run:
            self.assertEqual(run_terminal_shard.main(), 7)
        run.assert_called_once_with(
            ["flutter", "test", *run_terminal_shard.shard_files(PACKAGE, 1)], check=False)

    def test_fast_lanes_partition_pty_and_terminal_commands_and_keep_failures(self):
        import os
        import shutil
        import tempfile

        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for directory in ('tools/ci', 'packages/ianvs_pty',
                              'packages/ianvs_terminal', 'bin'):
                (root / directory).mkdir(parents=True)
            script = root / 'tools/ci/verify_flutter_fast.sh'
            shutil.copy(ROOT / 'tools/ci/verify_flutter_fast.sh', script)
            probe = root / 'bin/python3'
            probe.write_text(
                '#!/bin/sh\n'
                'printf "%s\\n" "$*" >> "$PROBE_LOG"\n'
                'if [ -n "$PROBE_FAIL" ]; then\n'
                '  case "$*" in *"$PROBE_FAIL"*) exit 7 ;; esac\n'
                'fi\n')
            probe.chmod(0o755)
            log = root / 'commands'
            commands = []
            for lane in ('pty', '0', '1', '2'):
                log.write_text('')
                env = dict(os.environ, PATH=str(root / 'bin') + ':' + os.environ['PATH'],
                           TERMINAL_FAST_SHARD=lane, PROBE_LOG=str(log), PROBE_FAIL='')
                result = subprocess.run(['bash', str(script)], env=env,
                                        capture_output=True, text=True)
                self.assertEqual(result.returncode, 0, result.stderr)
                lines = log.read_text().splitlines()
                self.assertEqual(len(lines), 2, lines)
                self.assertIn('PR native debug build', lines[0])
                self.assertIn('PR PTY tests' if lane == 'pty' else
                              'PR terminal tests shard ' + lane, lines[1])
                commands.extend(lines)
                env['PROBE_FAIL'] = 'PR PTY tests' if lane == 'pty' else 'PR terminal tests'
                result = subprocess.run(['bash', str(script)], env=env,
                                        capture_output=True, text=True)
                self.assertEqual(result.returncode, 7)
            self.assertEqual(sum('PR PTY tests' in line for line in commands), 1)
            self.assertEqual(sum('PR terminal tests shard' in line for line in commands), 3)

    def test_default_matrix_runs_pty_and_the_complete_terminal_suite(self):
        import os
        import shutil
        import tempfile

        workflow = (ROOT / '.github/workflows/verify.yml').read_text()
        self.assertIn('needs.changes.outputs.terminal_shards', workflow)
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for directory in ('tools/ci', 'packages/ianvs_pty',
                              'packages/ianvs_terminal', 'bin'):
                (root / directory).mkdir(parents=True)
            script = root / 'tools/ci/verify_flutter_fast.sh'
            shutil.copy(ROOT / 'tools/ci/verify_flutter_fast.sh', script)
            probe = root / 'bin/python3'
            probe.write_text(
                '#!/bin/sh\n'
                'printf "%s|%s\\n" "$PWD" "$*" >> "$PROBE_LOG"\n'
                'if [ "$PROBE_FAIL" = 1 ]; then\n'
                '  case "$*" in *"PR terminal tests"*) exit 7 ;; esac\n'
                'fi\n')
            probe.chmod(0o755)
            log = root / 'commands'
            env = dict(os.environ, PATH=str(root / 'bin') + ':' + os.environ['PATH'],
                       TERMINAL_FAST_SHARD='terminal', PROBE_LOG=str(log), PROBE_FAIL='0')
            result = subprocess.run(['bash', str(script)], env=env,
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            lines = log.read_text().splitlines()
            self.assertEqual(len(lines), 2, lines)
            self.assertIn('PR native debug build', lines[0])
            self.assertTrue(lines[1].startswith(str(root / 'packages/ianvs_terminal') + '|'))
            self.assertTrue(lines[1].endswith('PR terminal tests -- flutter test'), lines[1])
            self.assertNotIn('PR PTY tests', '\n'.join(lines))
            env['PROBE_FAIL'] = '1'
            result = subprocess.run(['bash', str(script)], env=env,
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 7)
