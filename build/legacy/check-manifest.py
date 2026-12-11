#!/usr/bin/env python3
"""Audit the exact Android 5.0.0_r1 manifest entries needed by this port."""
import sys
import xml.etree.ElementTree as ET

if len(sys.argv) != 2:
    raise SystemExit("usage: check-manifest.py /path/to/default.xml")

manifest_path = sys.argv[1]
root = ET.parse(manifest_path).getroot()
default = root.find("default")
default_remote = default.get("remote") if default is not None else None
default_revision = default.get("revision") if default is not None else None
remotes = {node.get("name"): node.get("fetch") for node in root.findall("remote")}

projects = {}
for node in root.findall("project"):
    path = node.get("path") or node.get("name")
    if path in projects:
        raise SystemExit("duplicate manifest project path: " + path)
    projects[path] = node

required = [
    "build",
    "frameworks/base",
    "frameworks/native",
    "system/core",
    "packages/apps/Launcher2",
    "prebuilts/gcc/linux-x86/aarch64/aarch64-linux-android-4.9",
    "prebuilts/gcc/linux-x86/arm/arm-linux-androideabi-4.8",
]

missing = [path for path in required if path not in projects]
if missing:
    raise SystemExit("missing required android-5.0.0_r1 manifest projects: " + ", ".join(missing))

print("AOSP manifest tag: android-5.0.0_r1")
for path in required:
    node = projects[path]
    remote = node.get("remote") or default_remote
    revision = node.get("revision") or default_revision
    if not remote or remote not in remotes:
        raise SystemExit("missing/unknown remote for manifest project: " + path)
    if not revision:
        raise SystemExit("missing effective revision for manifest project: " + path)
    print("{}\tremote={}\trevision={}\tfetch={}".format(
        path, remote, revision, remotes[remote]))
print("All required source and target-toolchain projects are present in the pinned manifest.")
