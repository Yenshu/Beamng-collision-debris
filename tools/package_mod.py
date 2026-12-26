#!/usr/bin/env python3
# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Packages the release mod and the separate collision-test harness."""

from __future__ import annotations

import os
import tempfile
import zipfile
from pathlib import Path

from dds_compressonator import (
    cooked_dds_name,
    cook_texture,
    ensure_compressonator,
    is_cooker_png,
    validate_cooked_dds,
)

ROOT = Path(__file__).resolve().parent.parent
DIST_DIR = ROOT / "dist"
RELEASE_ZIP = DIST_DIR / "yenshu_collision_debris.zip"
TEST_HARNESS_ZIP = DIST_DIR / "yenshu_collision_debris_test_harness.zip"
RELEASE_DIRS = ("scripts", "lua", "art", "ui/ui-vue")
TEST_HARNESS_DIRS = ("levels", "ui/modules")
TEST_HARNESS_ROOT = ROOT / "dev" / "collision_test"


def mod_files(include_dirs: tuple[str, ...], source_root: Path) -> list[Path]:
    files = []
    for rel_dir in include_dirs:
        files.extend(path for path in sorted((source_root / rel_dir).rglob("*")) if path.is_file())
    return sorted(files)


def cooker_pngs(files: list[Path]) -> list[Path]:
    return [path for path in files if is_cooker_png(path)]


def package_zip(out_zip: Path, include_dirs: tuple[str, ...], executable, environment, source_root: Path = ROOT) -> None:
    files = mod_files(include_dirs, source_root)
    pngs = cooker_pngs(files)
    png_set = set(pngs)

    DIST_DIR.mkdir(parents=True, exist_ok=True)
    temporary_zip = DIST_DIR / (out_zip.name + ".tmp")
    added = 0
    cooked = 0
    try:
        with tempfile.TemporaryDirectory(prefix="collision-debris-dds-") as temporary_name:
            temporary_root = Path(temporary_name)
            with zipfile.ZipFile(temporary_zip, "w", compression=zipfile.ZIP_DEFLATED) as zf:
                for path in files:
                    if path in png_set:
                        continue
                    arcname = path.relative_to(source_root).as_posix()
                    zf.write(path, arcname)
                    added += 1

                for source in pngs:
                    relative = source.relative_to(source_root)
                    cooked_relative = relative.parent / cooked_dds_name(source)
                    cooked_path = temporary_root / cooked_relative
                    cook_texture(source, cooked_path, executable, environment)
                    validate_cooked_dds(cooked_path, source)
                    source_stat = source.stat()
                    os.utime(cooked_path, (source_stat.st_atime, source_stat.st_mtime))
                    zf.write(cooked_path, cooked_relative.as_posix())
                    added += 1
                    cooked += 1
        temporary_zip.replace(out_zip)
    finally:
        temporary_zip.unlink(missing_ok=True)

    print(
        f"Packaged {added} files into {out_zip} ({out_zip.stat().st_size} bytes); "
        f"cooked {cooked} PNG source textures to DDS"
    )


def main() -> None:
    executable, environment = ensure_compressonator()
    package_zip(RELEASE_ZIP, RELEASE_DIRS, executable, environment)
    package_zip(TEST_HARNESS_ZIP, TEST_HARNESS_DIRS, executable, environment, TEST_HARNESS_ROOT)


if __name__ == "__main__":
    main()
