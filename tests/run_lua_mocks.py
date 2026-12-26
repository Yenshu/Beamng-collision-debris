#!/usr/bin/env python3
# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TEST_DIR = ROOT / "tests" / "lua_mocks"


def main() -> int:
    tests = sorted(TEST_DIR.glob("test_*.py"))
    if not tests:
        print("No Lua mock tests found")
        return 1

    failures = []
    for test in tests:
        result = subprocess.run(
            [sys.executable, str(test)],
            cwd=ROOT,
            capture_output=True,
            text=True,
            timeout=30,
        )
        if result.returncode == 0:
            print(f"PASS {test.name}")
        else:
            failures.append((test, result))
            print(f"FAIL {test.name}")

    print(f"{len(tests) - len(failures)}/{len(tests)} Lua mock tests passed")
    for test, result in failures:
        output = (result.stdout + result.stderr).strip()
        print(f"\n--- {test.name} ---\n{output[-4000:]}")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
