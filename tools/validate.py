#!/usr/bin/env python3
"""Static checks for the Minescout Shaders pack.

Two jobs:

1. Compile every shader stage with glslangValidator. Iris has no offline
   compiler, so this is the only way to catch GLSL errors without launching
   Minecraft. `#include` is expanded first (Iris resolves it textually) and a
   line map is kept so diagnostics point at the real file and line.

2. Check the metadata that the compiler cannot see: DRAWBUFFERS targets,
   option declarations, and the screens/profiles/sliders in shaders.properties.

Every option value that changes `#if` branches is compiled as its own variant,
because code inside a disabled branch is otherwise never checked.
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHADERS = os.path.join(ROOT, "shaders")
PROPERTIES = os.path.join(SHADERS, "shaders.properties")

INCLUDE_RE = re.compile(r'^\s*#include\s+"([^"]+)"\s*$')
VERSION_RE = re.compile(r'^\s*#version\b')
DEFINE_RE = re.compile(r'^\s*(//\s*)?#define\s+([A-Za-z_][A-Za-z0-9_]*)\b(.*)$')
CONST_RE = re.compile(
    r'^\s*const\s+(?:int|float|bool|vec[234]|ivec[234])\s+'
    r'([A-Za-z_][A-Za-z0-9_]*)\s*=\s*([^;]+);\s*(?://\s*(.*))?$')
DRAWBUFFERS_RE = re.compile(r'/\*\s*DRAWBUFFERS\s*:\s*([0-9]*)\s*\*/')
ERROR_RE = re.compile(r'^(?:ERROR|WARNING):\s*(?:[^:]+:)?(\d+):\s*(.*)$')

DIMENSIONS = ["OVERWORLD", "NETHER", "END"]

# Options are declared with their shipped default here so the variants can
# rewrite them without re-parsing shaders/lib/settings.glsl.
VARIANTS = {
    "default": {},
    "low": {
        "shadowMapResolution": "512",
        "shadowDistance": "64.0",
        "SHADOW_QUALITY": "1",
        "SHADOW_SOFTNESS": "0.5",
        "SUN_STRENGTH": "0.0",
        "AMBIENT_STRENGTH": "0.5",
        "TORCH_STRENGTH": "0.0",
        "STARS": None,
        "FOG_STRENGTH": "0.5",
        "WATER_WAVES": None,
        "WATER_REFLECTION": "0.0",
        "TONEMAP": "1",
        "SATURATION": "0.8",
        "VIGNETTE": None,
    },
    "high": {
        "shadowMapResolution": "2048",
        "shadowDistance": "160.0",
        "SHADOW_QUALITY": "3",
        "SHADOW_SOFTNESS": "2.0",
        "SUN_STRENGTH": "2.0",
        "AMBIENT_STRENGTH": "2.0",
        "MIN_LIGHT": "0.1",
        "TORCH_STRENGTH": "2.0",
        "FOG_STRENGTH": "2.0",
        "SUNSET_STRENGTH": "1.5",
        "WATER_WAVE_HEIGHT": "2.0",
        "WATER_REFLECTION": "1.5",
        "WATER_ABSORPTION": "2.0",
        "EXPOSURE": "2.0",
        "TONEMAP": "3",
        "SATURATION": "1.2",
    },
    "alternate": {
        "SHADOW_QUALITY": "3",
        "TONEMAP": "1",
        "EXPOSURE": "0.5",
        "SATURATION": "1.0",
        "MIN_LIGHT": "0.0",
        "FOG_STRENGTH": "0.0",
        "WATER_ABSORPTION": "0.0",
        "WATER_WAVE_HEIGHT": "0.25",
        "SUNSET_STRENGTH": "0.0",
    },
}


class Failure(Exception):
    pass


def read(path):
    with open(path, encoding="utf-8") as handle:
        return handle.read()


def expand(path, lines, seen):
    """Expand #include into a list of (text, origin_file, origin_line)."""
    path = os.path.abspath(path)
    if not os.path.exists(path):
        raise Failure("missing include target: %s" % path)
    if path in seen:
        raise Failure("recursive include: %s" % path)
    seen = seen | {path}

    out = []
    for number, text in enumerate(read(path).split("\n"), 1):
        match = INCLUDE_RE.match(text)
        if match:
            target = match.group(1)
            if target.startswith("/"):
                target_path = os.path.join(SHADERS, target.lstrip("/"))
            else:
                target_path = os.path.join(os.path.dirname(path), target)
            out.extend(expand(target_path, lines, seen))
        else:
            out.append((text, path, number))
    return out


def apply_variant(expanded, overrides):
    """Rewrite option declarations in the expanded source."""
    result = []
    for text, origin, number in expanded:
        match = DEFINE_RE.match(text)
        if match:
            commented, name, rest = match.groups()
            if name in overrides:
                value = overrides[name]
                if value is None:
                    text = "//#define %s%s" % (name, rest)
                else:
                    text = "#define %s %s" % (name, value)
        else:
            match = CONST_RE.match(text)
            if match and match.group(1) in overrides:
                name = match.group(1)
                comment = match.group(3) or ""
                text = "const %s %s = %s; // %s" % (
                    "int" if name == "shadowMapResolution" else "float",
                    name, overrides[name], comment)
        result.append((text, origin, number))
    return result


def write_stage(expanded, dimension, tmpdir, stage_name):
    """Write the expanded source with Iris-style macros injected."""
    lines = []
    injected = False
    for text, _, _ in expanded:
        lines.append(text)
        if not injected and VERSION_RE.match(text):
            lines.append("#define MC_VERSION 26030000")
            lines.append("#define IS_IRIS 1")
            lines.append("#define IRIS_VERSION 11107")
            lines.append("#define DIMENSION_%s" % dimension)
            lines.append("#define MC_GLSL_VERSION 330")
            injected = True
    if not injected:
        raise Failure("%s: no #version directive" % stage_name)
    path = os.path.join(tmpdir, stage_name)
    with open(path, "w", encoding="utf-8") as handle:
        handle.write("\n".join(lines) + "\n")
    return path, len(lines) - len(expanded)


def compile_stage(path, stage, line_map, injected):
    stage_flag = "vert" if stage.endswith("vsh") else "frag"
    proc = subprocess.run(
        ["glslangValidator", "-S", stage_flag, path],
        capture_output=True, text=True)
    problems = []
    if proc.returncode != 0:
        for line in (proc.stdout + proc.stderr).split("\n"):
            match = ERROR_RE.match(line.strip())
            if not match:
                continue
            number = int(match.group(1)) - injected
            message = match.group(2)
            if 1 <= number <= len(line_map):
                origin, origin_line = line_map[number - 1]
                where = "%s:%d" % (os.path.relpath(origin, ROOT), origin_line)
            else:
                where = "%s:%d" % (os.path.basename(path), number)
            problems.append("%s: %s" % (where, message))
        if not problems:
            problems.append("%s: glslang failed:\n%s%s" % (
                os.path.basename(path), proc.stdout, proc.stderr))
    return problems


def discover_programs():
    programs = {}
    for name in sorted(os.listdir(SHADERS)):
        stem, ext = os.path.splitext(name)
        if ext in (".vsh", ".fsh"):
            programs.setdefault(stem, {})[ext] = os.path.join(SHADERS, name)
    return programs


def check_pairs(programs, problems):
    for name, stages in sorted(programs.items()):
        if ".vsh" not in stages:
            problems.append("%s: fragment shader without a vertex shader" % name)
        if ".fsh" not in stages:
            problems.append("%s: vertex shader without a fragment shader" % name)


def check_drawbuffers(programs, problems):
    for name, stages in sorted(programs.items()):
        if ".fsh" not in stages:
            continue
        source = read(stages[".fsh"])
        targets = DRAWBUFFERS_RE.findall(source)
        writes = sorted({int(n) for n in re.findall(r'gl_FragData\[(\d+)\]', source)})
        if name == "final":
            if targets:
                problems.append("final.fsh: DRAWBUFFERS is meaningless for the backbuffer pass")
            continue
        if not targets and writes:
            problems.append("%s.fsh: writes gl_FragData but has no DRAWBUFFERS" % name)
            continue
        if not targets:
            continue
        indices = [int(c) for c in targets[0]]
        if any(i > 9 for i in indices):
            problems.append("%s.fsh: DRAWBUFFERS may only reference 0..9" % name)
        if writes != list(range(len(indices))):
            problems.append(
                "%s.fsh: DRAWBUFFERS lists %d targets but the shader writes %s"
                % (name, len(indices), writes or "nothing"))


def collect_options():
    """Return (options, consts) declared in shaders/lib/settings.glsl."""
    options, consts = {}, {}
    source = read(os.path.join(SHADERS, "lib", "settings.glsl"))
    for line in source.split("\n"):
        match = DEFINE_RE.match(line)
        if match:
            commented, name, rest = match.groups()
            if name in ("MINESCOUT_SETTINGS_GLSL",):
                continue
            values = re.search(r'\[([^\]]*)\]', rest)
            options[name] = {
                "boolean": not rest.strip() or values is None and not re.search(
                    r'^\s+\S', rest),
                "values": values.group(1).split() if values else [],
            }
            continue
        match = CONST_RE.match(line)
        if match:
            values = re.search(r'\[([^\]]*)\]', match.group(3) or "")
            consts[match.group(1)] = {
                "values": values.group(1).split() if values else [],
            }
    return options, consts


def parse_properties(problems):
    if not os.path.exists(PROPERTIES):
        problems.append("shaders.properties: missing")
        return {}
    entries = {}
    for line in read(PROPERTIES).split("\n"):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        if "=" not in stripped:
            problems.append("shaders.properties: cannot parse %r" % stripped)
            continue
        key, value = stripped.split("=", 1)
        entries[key.strip()] = value.strip()
    return entries


def check_properties(problems):
    options, consts = collect_options()
    known = set(options) | set(consts)
    entries = parse_properties(problems)

    screens = {key[7:] for key in entries if key.startswith("screen.")}
    referenced_screens = set()

    for key in ("screen",):
        for token in entries.get(key, "").split():
            if token.startswith("[") and token.endswith("]"):
                referenced_screens.add(token[1:-1])

    for key, value in entries.items():
        if key.startswith("screen.") and not key.endswith(".columns"):
            referenced_screens.add(key[7:])
            for token in value.split():
                if token.startswith("[") and token.endswith("]"):
                    referenced_screens.add(token[1:-1])
                    continue
                if token in ("*", "<empty>", "<profile>"):
                    continue
                if token not in known:
                    problems.append(
                        "shaders.properties: %s references unknown option %r"
                        % (key, token))

    for screen in sorted(referenced_screens):
        if "screen.%s" % screen not in entries:
            problems.append(
                "shaders.properties: [%s] has no screen.%s definition"
                % (screen, screen))

    for token in entries.get("sliders", "").split():
        if token not in known:
            problems.append("shaders.properties: sliders lists unknown option %r" % token)
        elif token in options and options[token]["boolean"]:
            problems.append("shaders.properties: sliders lists boolean option %r" % token)

    for key, value in entries.items():
        if not key.startswith("profile."):
            continue
        for token in value.split():
            if token.startswith("!program.") or token.startswith("program."):
                continue
            if token.startswith("!"):
                token = token[1:]
            name = re.split(r'[:=]', token, maxsplit=1)[0]
            if name.startswith("profile."):
                continue
            if name not in known:
                problems.append(
                    "shaders.properties: %s references unknown option %r" % (key, name))

    return options, consts


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--verbose", action="store_true")
    parser.add_argument("--only-variant", default=None)
    args = parser.parse_args()

    if not shutil.which("glslangValidator"):
        print("glslangValidator not found; install glslang-tools", file=sys.stderr)
        return 2

    problems = []
    programs = discover_programs()
    check_pairs(programs, problems)
    check_drawbuffers(programs, problems)
    options, consts = check_properties(problems)

    compiled = 0
    variants = VARIANTS if args.only_variant is None else {
        args.only_variant: VARIANTS[args.only_variant]}

    with tempfile.TemporaryDirectory() as tmpdir:
        for variant_name, overrides in variants.items():
            for dimension in DIMENSIONS:
                for name, stages in sorted(programs.items()):
                    for ext, path in sorted(stages.items()):
                        try:
                            expanded = expand(path, [], frozenset())
                            expanded = apply_variant(expanded, overrides)
                            line_map = [(origin, number)
                                        for _, origin, number in expanded]
                            stage_path, injected = write_stage(
                                expanded, dimension, tmpdir,
                                "%s.%s" % (name, ext.lstrip(".")))
                            found = compile_stage(stage_path, ext, line_map, injected)
                        except Failure as error:
                            found = ["%s%s: %s" % (name, ext, error)]
                        compiled += 1
                        for problem in found:
                            problems.append("[%s/%s] %s" % (
                                variant_name, dimension, problem))

    print("compiled %d stages across %d variants and %d dimensions"
          % (compiled, len(variants), len(DIMENSIONS)))

    if problems:
        print("\n%d problem(s):" % len(problems))
        for problem in problems:
            print("  " + problem)
        return 1

    print("no problems found")
    return 0


if __name__ == "__main__":
    sys.exit(main())
