#!/usr/bin/env python3
"""Run one disjoint partition of the Flutter terminal package tests."""
import argparse
from pathlib import Path
import subprocess


def shard_files(root: Path, shard: int) -> list[str]:
    files = sorted(p.relative_to(root).as_posix()
                   for p in (root / "test").rglob("*_test.dart") if p.is_file())
    return files[shard::3]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("shard", type=int, choices=range(3))
    args = parser.parse_args()
    files = shard_files(Path.cwd(), args.shard)
    if not files:
        parser.error(f"shard {args.shard} has no test files")
    print(f"Terminal test shard {args.shard}: {len(files)} files", flush=True)
    return subprocess.run(["flutter", "test", *files], check=False).returncode


if __name__ == "__main__":
    raise SystemExit(main())
