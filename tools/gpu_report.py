#!/usr/bin/env python3
"""Report whether this machine can run Minecraft on a hardware GPU.

The shader pack can only be performance-tested on a real OpenGL driver. This
script collects the facts that decide whether that is possible: the OS, CPU,
DRM devices, PCI display adapters, and the GLX/Vulkan renderer strings. It
prints a markdown table and classifies the renderer as hardware, software, or
unknown.

    python3 tools/gpu_report.py
    python3 tools/gpu_report.py --json
"""

import argparse
import json
import os
import platform
import re
import shutil
import subprocess
import sys

SOFTWARE_MARKERS = (
    "llvmpipe",
    "softpipe",
    "swrast",
    "swiftshader",
    "microsoft basic render",
    "software rasterizer",
    "software renderer",
)


def command_output(command):
    if not shutil.which(command[0]):
        return ""
    try:
        proc = subprocess.run(command, capture_output=True, text=True, timeout=20)
    except (OSError, subprocess.SubprocessError):
        return ""
    return (proc.stdout + proc.stderr).strip()


def read_os_release(path="/etc/os-release"):
    values = {}
    try:
        with open(path, encoding="utf-8") as handle:
            for line in handle:
                if "=" not in line:
                    continue
                key, value = line.rstrip("\n").split("=", 1)
                values[key] = value.strip('"')
    except OSError:
        pass
    return values.get("PRETTY_NAME", platform.platform())


def read_cpu(path="/proc/cpuinfo"):
    try:
        with open(path, encoding="utf-8") as handle:
            for line in handle:
                if line.startswith("model name"):
                    return line.split(":", 1)[1].strip()
    except OSError:
        pass
    return platform.processor() or "unknown"


def classify_renderer(renderer):
    if not renderer:
        return "unknown"
    lower = renderer.lower()
    if any(marker in lower for marker in SOFTWARE_MARKERS):
        return "software"
    return "hardware"


def parse_glxinfo(text):
    fields = {}
    patterns = {
        "vendor": r"OpenGL vendor string:\s*(.*)",
        "renderer": r"OpenGL renderer string:\s*(.*)",
        "version": r"OpenGL version string:\s*(.*)",
        "core_version": r"OpenGL core profile version string:\s*(.*)",
        "video_memory": r"Video memory:\s*(.*)",
    }
    for key, pattern in patterns.items():
        match = re.search(pattern, text)
        if match:
            fields[key] = match.group(1).strip()
    return fields


def parse_vulkan(text):
    fields = {}
    for key, pattern in (
        ("device", r"deviceName\s*=\s*(.*)"),
        ("driver", r"driverName\s*=\s*(.*)"),
        ("driver_info", r"driverInfo\s*=\s*(.*)"),
        ("api_version", r"apiVersion\s*=\s*(.*)"),
    ):
        match = re.search(pattern, text)
        if match:
            fields[key] = match.group(1).strip()
    return fields


def collect():
    glx = parse_glxinfo(command_output(["glxinfo", "-B"]))
    vulkan = parse_vulkan(command_output(["vulkaninfo", "--summary"]))
    renderer = glx.get("renderer") or vulkan.get("device", "")

    dri = []
    try:
        dri = sorted(os.listdir("/dev/dri"))
    except OSError:
        pass

    if not renderer and not dri:
        acceleration = "unavailable"
    else:
        acceleration = classify_renderer(renderer)

    report = {
        "os": read_os_release(),
        "cpu": read_cpu(),
        "kernel": platform.release(),
        "dri_devices": dri,
        "pci_display": command_output(
            ["bash", "-lc", "lspci -nn 2>/dev/null | grep -Ei 'vga|3d|display'"]),
        "nvidia": command_output(
            ["nvidia-smi", "--query-gpu=name,driver_version,memory.total",
             "--format=csv,noheader"]),
        "glx": glx,
        "vulkan": vulkan,
        "renderer": renderer,
        "acceleration": acceleration,
    }
    return report


def as_markdown(report):
    lines = ["| Field | Value |", "| --- | --- |"]
    lines.append("| OS | %s |" % report["os"])
    lines.append("| CPU | %s |" % report["cpu"])
    lines.append("| Kernel | %s |" % report["kernel"])
    lines.append("| DRM devices | %s |" % (", ".join(report["dri_devices"]) or "none"))
    pci = report["pci_display"].replace("\n", "<br>") or "none"
    lines.append("| PCI display | %s |" % pci)
    if report["nvidia"]:
        nvidia = report["nvidia"].replace("\n", "<br>")
        lines.append("| NVIDIA | %s |" % nvidia)
    if report["glx"]:
        for key, value in sorted(report["glx"].items()):
            lines.append("| GLX %s | %s |" % (key, value))
    if report["vulkan"]:
        for key, value in sorted(report["vulkan"].items()):
            lines.append("| Vulkan %s | %s |" % (key, value))
    lines.append("| Renderer | %s |" % (report["renderer"] or "not detected"))
    lines.append("| Acceleration | **%s** |" % report["acceleration"])
    return "\n".join(lines)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--json", action="store_true", help="print JSON")
    args = parser.parse_args(argv)

    report = collect()
    if args.json:
        print(json.dumps(report, indent=2, sort_keys=True))
    else:
        print(as_markdown(report))
    return 0


if __name__ == "__main__":
    sys.exit(main())
