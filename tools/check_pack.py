#!/usr/bin/env python3
"""Check that the committed pack archive matches the shader sources.

`dist/Minescout Shaders.zip` is committed so the repository can be dropped
straight into `shaderpacks/`, which means it goes stale whenever `shaders/`
changes without a rebuild. Compares entry by entry rather than by file hash:
the zlib output differs between platforms, the contents do not.
"""

import os
import sys
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from package_pack import OUT_DIR, PACK_NAME, collect  # noqa: E402


def main():
    path = os.path.join(OUT_DIR, PACK_NAME)
    if not os.path.exists(path):
        print("missing %s, run `make pack`" % os.path.relpath(path), file=sys.stderr)
        return 1

    sources = dict((rel, full) for full, rel in collect())
    problems = []

    with zipfile.ZipFile(path) as archive:
        packed = set(archive.namelist())
        for rel, full in sorted(sources.items()):
            if rel not in packed:
                problems.append("%s: missing from archive" % rel)
                continue
            with open(full, "rb") as handle:
                if archive.read(rel) != handle.read():
                    problems.append("%s: archive holds an older copy" % rel)
        for rel in sorted(packed - set(sources)):
            problems.append("%s: in archive but not in shaders/" % rel)

    if problems:
        print("dist archive is stale, run `make pack`:", file=sys.stderr)
        for line in problems:
            print("  " + line, file=sys.stderr)
        return 1

    print("dist archive matches %d files" % len(sources))
    return 0


if __name__ == "__main__":
    sys.exit(main())
