#!/usr/bin/env python3
"""Zip the shader pack the way Iris expects it.

The archive contains a single top-level `shaders/` directory and nothing else.
The archive name is what Iris shows in the shader pack list, which is why it
keeps the space in "Minescout Shaders".

It is written to `dist/` and committed, so the repository can be dropped
straight into `shaderpacks/`. tools/check_pack.py fails when it goes stale.
"""

import os
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHADERS = os.path.join(ROOT, "shaders")
OUT_DIR = os.path.join(ROOT, "dist")
PACK_NAME = "Minescout Shaders.zip"

# Developer notes that do not belong in a distributed pack.
EXCLUDE = {"shaders/README.md"}

FIXED_TIME = (2026, 1, 1, 0, 0, 0)


def collect():
    entries = []
    for directory, subdirs, files in os.walk(SHADERS):
        subdirs[:] = sorted(d for d in subdirs if not d.startswith("."))
        for name in sorted(files):
            if name.startswith("."):
                continue
            full = os.path.join(directory, name)
            rel = os.path.relpath(full, ROOT).replace(os.sep, "/")
            if rel in EXCLUDE:
                continue
            entries.append((full, rel))
    return entries


def main():
    entries = collect()
    if not entries:
        print("nothing to package", file=sys.stderr)
        return 1

    required = "shaders/shaders.properties"
    if not any(rel == required for _, rel in entries):
        print("missing %s" % required, file=sys.stderr)
        return 1

    os.makedirs(OUT_DIR, exist_ok=True)
    out_path = os.path.join(OUT_DIR, PACK_NAME)

    with zipfile.ZipFile(out_path, "w", zipfile.ZIP_DEFLATED) as archive:
        for full, rel in entries:
            info = zipfile.ZipInfo(rel, date_time=FIXED_TIME)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            with open(full, "rb") as handle:
                archive.writestr(info, handle.read())

    size = os.path.getsize(out_path)
    print("wrote %s (%d files, %.1f KiB)"
          % (os.path.relpath(out_path, ROOT), len(entries), size / 1024.0))
    return 0


if __name__ == "__main__":
    sys.exit(main())
