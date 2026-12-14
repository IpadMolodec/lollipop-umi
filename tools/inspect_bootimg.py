#!/usr/bin/env python3
"""Inspect and optionally unpack an Android boot image (header versions 0-2).

This deliberately supports the legacy layout expected for the original Android 10
Mi 10 boot image. It refuses v3/v4 rather than guessing vendor_boot semantics.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
from pathlib import Path

MAGIC = b"ANDROID!"
V0_HEADER_BYTES = 1632
V1_HEADER_BYTES = 1648
V2_HEADER_BYTES = 1660


def u32(data: bytes, offset: int) -> int:
    if offset + 4 > len(data):
        raise ValueError(f"truncated header at offset {offset}")
    return struct.unpack_from("<I", data, offset)[0]


def u64(data: bytes, offset: int) -> int:
    if offset + 8 > len(data):
        raise ValueError(f"truncated header at offset {offset}")
    return struct.unpack_from("<Q", data, offset)[0]


def align(value: int, alignment: int) -> int:
    return (value + alignment - 1) & ~(alignment - 1)


def decode_cstr(raw: bytes) -> str:
    return raw.split(b"\0", 1)[0].decode("utf-8", errors="replace")


def inspect(image: bytes) -> dict:
    if len(image) < V0_HEADER_BYTES:
        raise ValueError("file is smaller than the legacy Android boot header")
    if image[:8] != MAGIC:
        raise ValueError("missing ANDROID! boot image magic")

    kernel_size = u32(image, 8)
    ramdisk_size = u32(image, 16)
    second_size = u32(image, 24)
    page_size = u32(image, 36)
    version = u32(image, 40)

    if version not in (0, 1, 2):
        raise ValueError(
            f"boot header version {version} is not supported; "
            "v3/v4 use vendor_boot and a different layout"
        )
    if page_size < 2048 or page_size > 65536 or page_size & (page_size - 1):
        raise ValueError(f"invalid legacy boot page size: {page_size}")
    if kernel_size == 0:
        raise ValueError("kernel section is empty")
    if len(image) < page_size:
        raise ValueError("file is shorter than one boot page")

    minimum_header = {0: V0_HEADER_BYTES, 1: V1_HEADER_BYTES, 2: V2_HEADER_BYTES}[version]
    if len(image) < minimum_header:
        raise ValueError(f"truncated version-{version} header")

    name = decode_cstr(image[48:64])
    cmdline = decode_cstr(image[64:576] + image[608:1632])
    os_version = u32(image, 44)

    recovery_dtbo_size = 0
    recovery_dtbo_offset = 0
    dtb_size = 0
    dtb_addr = 0
    header_size = V0_HEADER_BYTES

    if version >= 1:
        recovery_dtbo_size = u32(image, 1632)
        recovery_dtbo_offset = u64(image, 1636)
        header_size = u32(image, 1644)
        if header_size < V1_HEADER_BYTES or header_size > page_size:
            raise ValueError(f"invalid header_size {header_size} for page size {page_size}")
    if version >= 2:
        dtb_size = u32(image, 1648)
        dtb_addr = u64(image, 1652)
        if header_size < V2_HEADER_BYTES:
            raise ValueError(f"version-2 header_size is too small: {header_size}")

    kernel_start = page_size
    kernel_end = kernel_start + kernel_size
    ramdisk_start = align(kernel_end, page_size)
    ramdisk_end = ramdisk_start + ramdisk_size
    second_start = align(ramdisk_end, page_size)
    second_end = second_start + second_size

    if version >= 1 and recovery_dtbo_size:
        recovery_start = recovery_dtbo_offset
        if recovery_start < second_end or recovery_start % page_size:
            raise ValueError("recovery_dtbo_offset overlaps earlier sections or is unaligned")
    else:
        recovery_start = align(second_end, page_size)
    recovery_end = recovery_start + recovery_dtbo_size
    dtb_start = align(recovery_end, page_size)
    dtb_end = dtb_start + dtb_size

    sections = {
        "kernel": (kernel_start, kernel_end, kernel_size),
        "ramdisk": (ramdisk_start, ramdisk_end, ramdisk_size),
        "second": (second_start, second_end, second_size),
    }
    if version >= 1:
        sections["recovery_dtbo"] = (recovery_start, recovery_end, recovery_dtbo_size)
    if version >= 2:
        sections["dtb"] = (dtb_start, dtb_end, dtb_size)

    for label, (start, end, size) in sections.items():
        if size and (start < minimum_header or end > len(image)):
            raise ValueError(f"{label} section is outside the image: {start}..{end}")

    used_end = max((end for _, end, size in sections.values() if size), default=page_size)
    return {
        "format": "ANDROID!",
        "header_version": version,
        "header_size": header_size,
        "page_size": page_size,
        "os_version_raw": os_version,
        "name": name,
        "cmdline": cmdline,
        "image_size": len(image),
        "sha256": hashlib.sha256(image).hexdigest(),
        "sections": {
            section: {"offset": start, "size": size, "end": end}
            for section, (start, end, size) in sections.items()
        },
        "dtb_load_address": dtb_addr if version >= 2 else None,
        "trailing_bytes_after_last_section": len(image) - used_end,
        "_ranges": {section: (start, end) for section, (start, end, _) in sections.items()},
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("boot_img", type=Path)
    parser.add_argument("--extract-dir", type=Path)
    args = parser.parse_args()

    try:
        blob = args.boot_img.read_bytes()
        result = inspect(blob)
        ranges = result.pop("_ranges")
        if args.extract_dir:
            if args.extract_dir.exists():
                if not args.extract_dir.is_dir():
                    raise ValueError("extract path exists and is not a directory")
                if any(args.extract_dir.iterdir()):
                    raise ValueError(
                        f"refusing to extract into non-empty directory: {args.extract_dir}"
                    )
            else:
                args.extract_dir.mkdir(parents=True)
            for section, (start, end) in ranges.items():
                if end > start:
                    (args.extract_dir / f"{section}.bin").write_bytes(blob[start:end])
            (args.extract_dir / "boot-image.json").write_text(
                json.dumps(result, indent=2) + "\n", encoding="utf-8"
            )
        print(json.dumps(result, indent=2))
        return 0
    except (OSError, ValueError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
