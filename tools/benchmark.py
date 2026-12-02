#!/usr/bin/env python3
"""Summarise a frame-time log so shader-pack runs can be compared.

The pack cannot be benchmarked in this repository's container: there is no GPU
and no /dev/dri. This script is the measurement half of the procedure in
docs/BENCHMARKING.md. It accepts the CSV that MangoHud writes (a `frametime`
column in milliseconds, or an `fps` column) and prints average FPS, average
frame time, and 1% / 0.1% lows.

    python3 tools/benchmark.py stats run.csv --drop-first 120
    python3 tools/benchmark.py stats potato.csv low.csv high.csv --json
"""

import argparse
import csv
import json
import math
import os
import sys

FRAME_COLUMNS = ("frametime", "frame_time_ms", "frame_time", "frametime_ms", "ms")
FPS_COLUMNS = ("fps", "frames_per_second")


def _column_index(header, column):
    if column:
        if column not in header:
            raise ValueError("column %r not found in %s" % (column, header))
        return header.index(column), False
    for name in FRAME_COLUMNS:
        if name in header:
            return header.index(name), False
    for name in FPS_COLUMNS:
        if name in header:
            return header.index(name), True
    raise ValueError(
        "no frame-time column in %s; pass --column" % (header,))


def load_frame_times(path, column=None, drop_first=0):
    """Return frame times in milliseconds from a CSV log."""
    with open(path, newline="", encoding="utf-8", errors="replace") as handle:
        reader = csv.reader(handle)
        try:
            header = next(reader)
        except StopIteration:
            return []
        header = [name.strip().lower() for name in header]
        index, is_fps = _column_index(header, column.lower() if column else None)

        times = []
        for row in reader:
            if index >= len(row):
                continue
            try:
                value = float(row[index])
            except ValueError:
                continue
            if value <= 0.0:
                continue
            times.append(1000.0 / value if is_fps else value)

    if drop_first > 0:
        times = times[drop_first:]
    return times


def percentile(sorted_values, fraction):
    if not sorted_values:
        return 0.0
    if len(sorted_values) == 1:
        return sorted_values[0]
    position = (len(sorted_values) - 1) * fraction
    lower = int(math.floor(position))
    upper = int(math.ceil(position))
    if lower == upper:
        return sorted_values[lower]
    weight = position - lower
    return sorted_values[lower] * (1.0 - weight) + sorted_values[upper] * weight


def summarize(times):
    if not times:
        return {
            "frames": 0,
            "duration_s": 0.0,
            "avg_fps": 0.0,
            "avg_frame_ms": 0.0,
            "p95_frame_ms": 0.0,
            "p99_frame_ms": 0.0,
            "fps_1pct_low": 0.0,
            "fps_0_1pct_low": 0.0,
        }
    ordered = sorted(times)
    mean = sum(times) / len(times)
    p95 = percentile(ordered, 0.95)
    p99 = percentile(ordered, 0.99)
    p999 = percentile(ordered, 0.999)
    return {
        "frames": len(times),
        "duration_s": sum(times) / 1000.0,
        "avg_fps": 1000.0 / mean,
        "avg_frame_ms": mean,
        "p95_frame_ms": p95,
        "p99_frame_ms": p99,
        "fps_1pct_low": 1000.0 / p99,
        "fps_0_1pct_low": 1000.0 / p999,
    }


def format_row(label, stats):
    return "| %s | %.1f | %.2f | %.1f | %.1f | %d |" % (
        label, stats["avg_fps"], stats["avg_frame_ms"],
        stats["fps_1pct_low"], stats["fps_0_1pct_low"], stats["frames"])


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", nargs="+", help="CSV frame-time logs")
    parser.add_argument("--column", default=None,
                        help="frame-time or FPS column name")
    parser.add_argument("--drop-first", type=int, default=0,
                        help="discard this many warm-up frames")
    parser.add_argument("--json", action="store_true", help="print JSON")
    args = parser.parse_args(argv)

    rows = []
    for path in args.files:
        try:
            times = load_frame_times(path, args.column, args.drop_first)
        except (OSError, ValueError) as error:
            print("%s: %s" % (path, error), file=sys.stderr)
            return 1
        rows.append((os.path.basename(path), summarize(times)))

    if args.json:
        print(json.dumps(
            {label: stats for label, stats in rows}, indent=2, sort_keys=True))
        return 0

    print("| Run | Avg FPS | Avg ms | 1% low | 0.1% low | Frames |")
    print("| --- | ---: | ---: | ---: | ---: | ---: |")
    for label, stats in rows:
        print(format_row(label, stats))
    return 0


if __name__ == "__main__":
    sys.exit(main())
