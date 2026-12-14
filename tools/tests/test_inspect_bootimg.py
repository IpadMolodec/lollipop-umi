#!/usr/bin/env python3
import contextlib
import io
import struct
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from tools import inspect_bootimg


def make_v0_image(kernel=b"KERN", ramdisk=b"RAMD", page_size=2048):
    image = bytearray(page_size * 2 + len(ramdisk))
    image[:8] = inspect_bootimg.MAGIC
    struct.pack_into("<I", image, 8, len(kernel))
    struct.pack_into("<I", image, 16, len(ramdisk))
    struct.pack_into("<I", image, 24, 0)
    struct.pack_into("<I", image, 36, page_size)
    struct.pack_into("<I", image, 40, 0)
    image[page_size:page_size + len(kernel)] = kernel
    ramdisk_start = inspect_bootimg.align(page_size + len(kernel), page_size)
    if len(image) < ramdisk_start + len(ramdisk):
        image.extend(b"\0" * (ramdisk_start + len(ramdisk) - len(image)))
    image[ramdisk_start:ramdisk_start + len(ramdisk)] = ramdisk
    return bytes(image)


class BootImageParserTests(unittest.TestCase):
    def test_rejects_empty_kernel_section(self):
        image = make_v0_image(kernel=b"")
        with self.assertRaisesRegex(ValueError, "kernel section is empty"):
            inspect_bootimg.inspect(image)

    def test_refuses_to_overwrite_nonempty_extract_directory(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            boot = root / "boot.img"
            boot.write_bytes(make_v0_image())
            out = root / "extract"
            out.mkdir()
            sentinel = out / "kernel.bin"
            sentinel.write_bytes(b"preserve-me")

            stderr = io.StringIO()
            with patch.object(sys, "argv", ["inspect_bootimg.py", str(boot),
                                            "--extract-dir", str(out)]):
                with contextlib.redirect_stderr(stderr):
                    result = inspect_bootimg.main()

            self.assertEqual(result, 2)
            self.assertIn("non-empty directory", stderr.getvalue())
            self.assertEqual(sentinel.read_bytes(), b"preserve-me")

    def test_extracts_valid_image_into_empty_directory(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            boot = root / "boot.img"
            boot.write_bytes(make_v0_image())
            out = root / "extract"
            stderr = io.StringIO()
            stdout = io.StringIO()
            with patch.object(sys, "argv", ["inspect_bootimg.py", str(boot),
                                            "--extract-dir", str(out)]):
                with contextlib.redirect_stderr(stderr), contextlib.redirect_stdout(stdout):
                    result = inspect_bootimg.main()

            self.assertEqual(result, 0, stderr.getvalue())
            self.assertEqual((out / "kernel.bin").read_bytes(), b"KERN")
            self.assertEqual((out / "ramdisk.bin").read_bytes(), b"RAMD")
            self.assertTrue((out / "boot-image.json").is_file())


if __name__ == "__main__":
    unittest.main()
