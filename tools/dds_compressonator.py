# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Compressonator-backed BeamNG texture cooking for packaging.

The repository keeps editable PNG sources. At packaging time this module converts
them to the DDS layouts BeamNG's texture cooker would produce: BC7 sRGB color,
BC5 normals, BC4 grayscale data, and BC7 linear multichannel data.
"""

from __future__ import annotations

import hashlib
import math
import os
import platform
import shutil
import struct
import subprocess
import tarfile
import tempfile
import urllib.request
import zipfile
from dataclasses import dataclass
from pathlib import Path

COMPRESSONATOR_VERSION = "4.6.0"
COMPRESSONATOR_BASE_URL = (
    "https://github.com/GPUOpen-Tools/compressonator/releases/download/"
    f"V{COMPRESSONATOR_VERSION}"
)

LINUX_ARCHIVE = {
    "url": f"{COMPRESSONATOR_BASE_URL}/compressonatorcli_linux_x86_64_{COMPRESSONATOR_VERSION}.tar.gz",
    "sha256": "b5e6b9d30c7beceba2c4c18517fa89c087274443fdd33488eef068433422d093",
}
WINDOWS_ARCHIVE = {
    "url": f"{COMPRESSONATOR_BASE_URL}/compressonatorcli-{COMPRESSONATOR_VERSION}-win64.zip",
    "sha256": "6fb42c9b7de0bd0f626bea8a17975a343f3cde7a5ef57a754582eb59b18543d5",
}
OPENEXR_DEBS = (
    {
        "url": "https://archive.ubuntu.com/ubuntu/pool/universe/i/ilmbase/libilmbase25_2.5.7-2_amd64.deb",
        "sha256": "4708a25787f6d8d38d30db21d1afbae473a9a8bd69e663f5ddd341836b39ef90",
    },
    {
        "url": "https://archive.ubuntu.com/ubuntu/pool/universe/o/openexr/libopenexr25_2.5.7-1_amd64.deb",
        "sha256": "18c83b13687efdb7e3eab668496ed148f69e399dffeffe972cc63aa12dd2134c",
    },
)

DXGI_BC4_UNORM = 80
DXGI_BC5_UNORM = 83
DXGI_BC7_UNORM = 98
DXGI_BC7_UNORM_SRGB = 99


class TextureCookError(RuntimeError):
    pass


@dataclass(frozen=True)
class TextureSpec:
    compressor_format: str
    dxgi_format: int
    block_bytes: int


@dataclass(frozen=True)
class PngInfo:
    width: int
    height: int
    bit_depth: int
    color_type: int


def png_info(path: Path) -> PngInfo:
    with path.open("rb") as handle:
        header = handle.read(29)
    if len(header) != 29 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise TextureCookError(f"{path}: invalid PNG header")
    width, height = struct.unpack_from(">II", header, 16)
    return PngInfo(width, height, header[24], header[25])


def cache_root() -> Path:
    override = os.environ.get("COLLISION_DEBRIS_CACHE_DIR")
    if override:
        return Path(override).expanduser()
    system = platform.system()
    if system == "Windows":
        base = os.environ.get("LOCALAPPDATA")
        if base:
            return Path(base) / "beamng-collision-debris"
        return Path.home() / "AppData" / "Local" / "beamng-collision-debris"
    if system == "Darwin":
        return Path.home() / "Library" / "Caches" / "beamng-collision-debris"
    return Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "beamng-collision-debris"


def texture_spec(path: Path) -> TextureSpec:
    info = png_info(path)
    if info.bit_depth != 8:
        raise TextureCookError(f"{path}: only 8-bit PNG textures are supported")
    if path.name.endswith((".color.png", ".normal.png")):
        if info.color_type not in {2, 6}:
            raise TextureCookError(f"{path}: color and normal textures must be RGB/RGBA PNGs")
        if path.name.endswith(".color.png"):
            return TextureSpec("BC7", DXGI_BC7_UNORM_SRGB, 16)
        return TextureSpec("BC5", DXGI_BC5_UNORM, 16)
    if path.name.endswith(".data.png"):
        if info.color_type == 0:
            return TextureSpec("BC4", DXGI_BC4_UNORM, 8)
        if info.color_type in {2, 6}:
            return TextureSpec("BC7", DXGI_BC7_UNORM, 16)
        raise TextureCookError(f"{path}: data textures must be grayscale or RGB/RGBA PNGs")
    raise TextureCookError(f"{path}: not a BeamNG cooker texture suffix")


def is_cooker_png(path: Path) -> bool:
    return path.name.endswith((".color.png", ".normal.png", ".data.png"))


def cooked_dds_name(path: Path) -> str:
    return path.name.removesuffix(".png") + ".dds"


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def download_verified(url: str, expected_sha256: str, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    if destination.is_file() and sha256_file(destination) == expected_sha256:
        return
    temporary = destination.with_suffix(destination.suffix + ".download")
    try:
        with urllib.request.urlopen(url, timeout=60) as response, temporary.open("wb") as output:
            shutil.copyfileobj(response, output)
        actual = sha256_file(temporary)
        if actual != expected_sha256:
            raise TextureCookError(
                f"download hash mismatch for {url}: expected {expected_sha256}, got {actual}"
            )
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)


def _safe_zip_extract(archive: Path, members: list[zipfile.ZipInfo], destination: Path) -> None:
    destination_resolved = destination.resolve()
    with zipfile.ZipFile(archive) as zf:
        for member in members:
            target = destination / member.filename
            resolved = target.resolve()
            if destination_resolved not in (resolved, *resolved.parents):
                raise TextureCookError(f"unsafe zip member path: {member.filename}")
            if member.is_dir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            with zf.open(member) as source, target.open("wb") as output:
                shutil.copyfileobj(source, output)


def _extract_linux_compressonator(archive: Path, destination: Path) -> Path:
    binary = destination / "compressonatorcli-bin"
    with tarfile.open(archive, "r:gz") as tf:
        member = next(
            (
                item
                for item in tf.getmembers()
                if item.isfile() and item.name.endswith("/compressonatorcli-bin")
            ),
            None,
        )
        if member is None:
            raise TextureCookError("Compressonator archive does not contain compressonatorcli-bin")
        source = tf.extractfile(member)
        if source is None:
            raise TextureCookError("could not read compressonatorcli-bin from archive")
        destination.mkdir(parents=True, exist_ok=True)
        with source, binary.open("wb") as output:
            shutil.copyfileobj(source, output)
    binary.chmod(0o755)
    return binary


def _extract_windows_compressonator(archive: Path, destination: Path) -> Path:
    root_name = f"compressonatorcli-{COMPRESSONATOR_VERSION}-win64/"
    with zipfile.ZipFile(archive) as zf:
        members = []
        for member in zf.infolist():
            if not member.filename.startswith(root_name):
                continue
            relative = member.filename[len(root_name) :]
            if not relative:
                continue
            first = relative.split("/", 1)[0]
            if "/" not in relative.strip("/") or first == "plugins":
                members.append(member)
    _safe_zip_extract(archive, members, destination)
    executable = destination / root_name / "compressonatorcli.exe"
    if not executable.is_file():
        raise TextureCookError("Compressonator archive does not contain compressonatorcli.exe")
    return executable


def _read_ar_member(archive: Path, wanted_prefix: str, output: Path) -> None:
    with archive.open("rb") as handle:
        if handle.read(8) != b"!<arch>\n":
            raise TextureCookError(f"{archive}: invalid deb archive header")
        while True:
            header = handle.read(60)
            if not header:
                break
            if len(header) != 60 or header[58:60] != b"\x60\n":
                raise TextureCookError(f"{archive}: invalid ar member header")
            name = header[0:16].decode("ascii", "replace").strip().removesuffix("/")
            try:
                size = int(header[48:58].decode("ascii").strip())
            except ValueError as exc:
                raise TextureCookError(f"{archive}: invalid ar member size") from exc
            if name.startswith(wanted_prefix):
                with output.open("wb") as member_output:
                    remaining = size
                    while remaining:
                        chunk = handle.read(min(1024 * 1024, remaining))
                        if not chunk:
                            raise TextureCookError(f"{archive}: truncated ar member {name}")
                        member_output.write(chunk)
                        remaining -= len(chunk)
                return
            handle.seek(size + (size % 2), os.SEEK_CUR)
    raise TextureCookError(f"{archive}: no {wanted_prefix} member found")


def _copy_symlinked_tree_contents(source: Path, destination: Path) -> None:
    destination.mkdir(parents=True, exist_ok=True)
    for entry in source.iterdir():
        target = destination / entry.name
        if entry.is_symlink():
            if target.exists() or target.is_symlink():
                target.unlink()
            os.symlink(os.readlink(entry), target)
        elif entry.is_file():
            shutil.copy2(entry, target)


def _extract_deb_libraries(deb: Path, destination: Path) -> None:
    with tempfile.TemporaryDirectory(prefix="collision-debris-deb-") as temporary_name:
        temporary = Path(temporary_name)
        data_tar = temporary / "data.tar"
        _read_ar_member(deb, "data.tar", data_tar)
        extract_root = temporary / "extract"
        extract_root.mkdir()
        try:
            subprocess.run(
                ["tar", "-xf", str(data_tar), "-C", str(extract_root)],
                check=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
            )
        except (OSError, subprocess.CalledProcessError) as exc:
            raise TextureCookError(
                "could not extract the Ubuntu OpenEXR runtime archive; GNU tar with zstd support is required"
            ) from exc
        library_dir = extract_root / "usr" / "lib" / "x86_64-linux-gnu"
        if not library_dir.is_dir():
            raise TextureCookError(f"{deb}: expected Ubuntu x86_64 library directory is missing")
        _copy_symlinked_tree_contents(library_dir, destination)


def ensure_linux_openexr_runtime(cache: Path) -> Path:
    runtime_dir = cache / "openexr-runtime-2.5"
    marker = runtime_dir / ".complete"
    if marker.is_file():
        return runtime_dir
    if runtime_dir.exists():
        shutil.rmtree(runtime_dir)
    runtime_dir.mkdir(parents=True)
    downloads = cache / "downloads"
    for index, package in enumerate(OPENEXR_DEBS):
        deb = downloads / Path(package["url"]).name
        download_verified(package["url"], package["sha256"], deb)
        _extract_deb_libraries(deb, runtime_dir)
    marker.write_text("complete\n", encoding="utf-8")
    return runtime_dir


def ensure_compressonator() -> tuple[Path, dict[str, str]]:
    override = os.environ.get("COLLISION_DEBRIS_COMPRESSONATOR")
    if override:
        executable = Path(override).expanduser()
        if not executable.is_file():
            raise TextureCookError(f"COLLISION_DEBRIS_COMPRESSONATOR does not exist: {executable}")
        return executable, dict(os.environ)

    system = platform.system()
    machine = platform.machine().lower()
    cache = cache_root() / f"compressonator-{COMPRESSONATOR_VERSION}"
    downloads = cache_root() / "downloads"

    if system == "Linux":
        if machine not in {"x86_64", "amd64"}:
            raise TextureCookError(
                f"automatic Compressonator download is not available for Linux/{machine}; "
                "set COLLISION_DEBRIS_COMPRESSONATOR to a compatible executable"
            )
        archive = downloads / Path(LINUX_ARCHIVE["url"]).name
        download_verified(LINUX_ARCHIVE["url"], LINUX_ARCHIVE["sha256"], archive)
        tool_dir = cache / "linux"
        executable = tool_dir / "compressonatorcli-bin"
        marker = tool_dir / ".complete"
        if not marker.is_file() or not executable.is_file():
            if tool_dir.exists():
                shutil.rmtree(tool_dir)
            executable = _extract_linux_compressonator(archive, tool_dir)
            marker.write_text("complete\n", encoding="utf-8")
        runtime = ensure_linux_openexr_runtime(cache_root())
        env = dict(os.environ)
        existing = env.get("LD_LIBRARY_PATH")
        env["LD_LIBRARY_PATH"] = str(runtime) + (os.pathsep + existing if existing else "")
        return executable, env

    if system == "Windows":
        if machine not in {"amd64", "x86_64"}:
            raise TextureCookError(
                f"automatic Compressonator download is not available for Windows/{machine}; "
                "set COLLISION_DEBRIS_COMPRESSONATOR to a compatible executable"
            )
        archive = downloads / Path(WINDOWS_ARCHIVE["url"]).name
        download_verified(WINDOWS_ARCHIVE["url"], WINDOWS_ARCHIVE["sha256"], archive)
        tool_dir = cache / "windows"
        executable = tool_dir / f"compressonatorcli-{COMPRESSONATOR_VERSION}-win64" / "compressonatorcli.exe"
        marker = tool_dir / ".complete"
        if not marker.is_file() or not executable.is_file():
            if tool_dir.exists():
                shutil.rmtree(tool_dir)
            executable = _extract_windows_compressonator(archive, tool_dir)
            marker.write_text("complete\n", encoding="utf-8")
        return executable, dict(os.environ)

    raise TextureCookError(
        f"automatic Compressonator download is not available for {system}; "
        "set COLLISION_DEBRIS_COMPRESSONATOR to a compatible executable"
    )


def _mip_level_count(width: int, height: int) -> int:
    return int(math.floor(math.log2(max(width, height)))) + 1


def canonicalize_dds(source: Path, destination: Path, spec: TextureSpec) -> None:
    data = source.read_bytes()
    if len(data) < 128 or data[:4] != b"DDS " or struct.unpack_from("<I", data, 4)[0] != 124:
        raise TextureCookError(f"{source}: invalid DDS header")
    height, width = struct.unpack_from("<II", data, 12)
    mip_count = struct.unpack_from("<I", data, 28)[0]
    if width <= 0 or height <= 0 or width & (width - 1) or height & (height - 1):
        raise TextureCookError(f"{source}: texture dimensions must be powers of two")
    expected_mips = _mip_level_count(width, height)
    if mip_count != expected_mips:
        raise TextureCookError(f"{source}: expected {expected_mips} mip levels, got {mip_count}")

    fourcc = data[84:88]
    if fourcc == b"DX10":
        encoded_format = struct.unpack_from("<I", data, 128)[0]
        expected_encoded_formats = {
            "BC7": {DXGI_BC7_UNORM, DXGI_BC7_UNORM_SRGB},
            "BC5": {DXGI_BC5_UNORM},
            "BC4": {DXGI_BC4_UNORM},
        }[spec.compressor_format]
        if encoded_format not in expected_encoded_formats:
            raise TextureCookError(
                f"{source}: expected {spec.compressor_format} payload, got DXGI format {encoded_format}"
            )
        encoded_header_size = 148
    elif spec.compressor_format == "BC5" and fourcc == b"ATI2":
        encoded_header_size = 128
    elif spec.compressor_format == "BC4" and fourcc == b"ATI1":
        encoded_header_size = 128
    else:
        raise TextureCookError(
            f"{source}: expected {spec.compressor_format} payload, got DDS FourCC {fourcc!r}"
        )
    payload = data[encoded_header_size:]
    expected_payload = 0
    for level in range(mip_count):
        mip_width = max(1, width >> level)
        mip_height = max(1, height >> level)
        expected_payload += ((mip_width + 3) // 4) * ((mip_height + 3) // 4) * spec.block_bytes
    if len(payload) != expected_payload:
        raise TextureCookError(
            f"{source}: compressed payload is {len(payload)} bytes, expected {expected_payload}"
        )

    base_linear_size = ((width + 3) // 4) * ((height + 3) // 4) * spec.block_bytes
    header = bytearray()
    header += b"DDS "
    header += struct.pack("<7I", 124, 0x000A1007, height, width, base_linear_size, 1, mip_count)
    header += struct.pack("<11I", *([0] * 11))
    header += struct.pack("<4I", 32, 4, int.from_bytes(b"DX10", "little"), 0)
    header += struct.pack("<4I", 0, 0, 0, 0)
    header += struct.pack("<5I", 0x00401008, 0, 0, 0, 0)
    header += struct.pack("<5I", spec.dxgi_format, 3, 0, 1, 0)
    if len(header) != 148:
        raise AssertionError("canonical DDS header construction error")
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(header + payload)


def cook_texture(
    source_png: Path,
    destination_dds: Path,
    executable: Path,
    environment: dict[str, str],
) -> None:
    spec = texture_spec(source_png)
    destination_dds.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="collision-debris-cook-") as temporary_name:
        temporary_output = Path(temporary_name) / "cooked.dds"
        command = [
            str(executable),
            "-silent",
            "-noprogress",
            "-fd",
            spec.compressor_format,
            "-mipsize",
            "1",
            str(source_png),
            str(temporary_output),
        ]
        try:
            result = subprocess.run(
                command,
                env=environment,
                check=False,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                timeout=120,
            )
        except (OSError, subprocess.TimeoutExpired) as exc:
            raise TextureCookError(f"could not run Compressonator for {source_png}: {exc}") from exc
        if result.returncode != 0 or not temporary_output.is_file():
            details = (result.stdout + "\n" + result.stderr).strip()
            raise TextureCookError(
                f"Compressonator failed for {source_png} with exit code {result.returncode}: {details[-1000:]}"
            )
        canonicalize_dds(temporary_output, destination_dds, spec)


def validate_cooked_dds(path: Path, source_png: Path) -> None:
    spec = texture_spec(source_png)
    data = path.read_bytes()[:148]
    if len(data) != 148 or data[:4] != b"DDS ":
        raise TextureCookError(f"{path}: invalid cooked DDS")
    height = struct.unpack_from("<I", data, 12)[0]
    width = struct.unpack_from("<I", data, 16)[0]
    mip_count = struct.unpack_from("<I", data, 28)[0]
    dxgi_format = struct.unpack_from("<I", data, 128)[0]
    info = png_info(source_png)
    if (width, height) != (info.width, info.height):
        raise TextureCookError(f"{path}: dimensions do not match {source_png}")
    if mip_count != _mip_level_count(width, height):
        raise TextureCookError(f"{path}: incomplete mip chain")
    if data[84:88] != b"DX10" or dxgi_format != spec.dxgi_format:
        raise TextureCookError(
            f"{path}: expected DXGI format {spec.dxgi_format}, got {dxgi_format}"
        )
