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
