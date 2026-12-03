#!/usr/bin/env python3
"""Build a root-layout shaderpack and compile/link each GLSL program."""
import os
import re
import subprocess
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACK = ROOT / "pack"
SHADERS = PACK / "shaders"
INCLUDE = re.compile(r'^\s*#\s*include\s+"([^"]+)"\s*(?://.*)?$')
# The loader declares dhMaterialId and its DH_BLOCK_* constants in DH programs;
# stand-ins let the validator compile them (the values are not used here).
DH_LOADER = ["-DdhMaterialId=0", "-DDH_BLOCK_ILLUMINATED=15", "-DDH_BLOCK_LAVA=7"]
SUFFIXES = {".vsh": ".vert", ".fsh": ".frag", ".gsh": ".geom",
            ".tcs": ".tesc", ".tes": ".tese", ".csh": ".comp"}


def expand(path, stack=()):
    path = path.resolve()
    if not path.is_relative_to(SHADERS) or path in stack:
        raise ValueError(f"Invalid or cyclic include: {path}")
    lines = []
    for line in path.read_text().splitlines():
        match = INCLUDE.fullmatch(line)
        if match:
            name = match.group(1)
            included = SHADERS / name[1:] if name.startswith("/") else path.parent / name
            lines.append(expand(included, (*stack, path)))
        else:
            lines.append(line)
    return "\n".join(lines) + "\n"


def main():
    validator = os.environ.get("GLSLANG_VALIDATOR", "glslangValidator")
    programs = {}
    with tempfile.TemporaryDirectory() as scratch:
        for source in sorted(SHADERS.rglob("*")):
            if source.suffix not in SUFFIXES:
                continue
            rel = source.relative_to(SHADERS)
            expanded = (Path(scratch) / rel).with_suffix(SUFFIXES[source.suffix])
            expanded.parent.mkdir(parents=True, exist_ok=True)
            expanded.write_text(expand(source))
            programs.setdefault(rel.with_suffix(""), []).append(str(expanded))
        required = {"gbuffers_terrain", "gbuffers_water", "gbuffers_textured", "gbuffers_basic",
                    "dh_terrain", "dh_water", "deferred", "composite", "composite1", "final"}
        for name in required:
            if not all((SHADERS / (name + ext)).is_file() for ext in (".vsh", ".fsh")):
                raise ValueError(f"Missing required vertex/fragment program: {name}")
        for name, stages in programs.items():
            # Loaders define DISTANT_HORIZONS only when DH is active: check both.
            for defines in ([], ["-DDISTANT_HORIZONS"]):
                print(f"Validating {name} {' '.join(defines)}", flush=True)
                loader = DH_LOADER if str(name).startswith("dh_") else []
                subprocess.run([validator, "-l", *defines, *loader, *stages], check=True)
    archive = ROOT / "dist/sunsunshader.zip"
    archive.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as out:
        for path in sorted([*PACK.rglob("*"), ROOT / "NOTICE"]):
            if path.is_file():
                name = path.relative_to(PACK).as_posix() if path.is_relative_to(PACK) else path.name
                info = zipfile.ZipInfo(name)
                info.compress_type = zipfile.ZIP_DEFLATED
                info.external_attr = 0o644 << 16
                out.writestr(info, path.read_bytes())
    with zipfile.ZipFile(archive) as built:
        if built.read("NOTICE") != (ROOT / "NOTICE").read_bytes():
            raise ValueError("Shaderpack NOTICE does not match the source")
    print(f"Built {archive}")


if __name__ == "__main__":
    main()
