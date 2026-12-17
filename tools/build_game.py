#!/usr/bin/env python3
"""Import the project and export its Windows build with the configured preset."""

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path
from typing import List, Optional


EXPORT_PRESET = "Survivor_Multiplayer_windows"
APP_ID = "480"
STEAM_RUNTIME_FILES = (
    "libgodotsteam.windows.template_release.x86_64.dll",
    "steam_api64.dll",
)


def find_godot(explicit_path: Optional[str]) -> str:
    candidates = [
        explicit_path,
        os.environ.get("GODOT_BIN"),
        shutil.which("godot"),
        shutil.which("godot4"),
    ]
    for candidate in candidates:
        if not candidate:
            continue
        path = Path(candidate)
        if path.is_file():
            return str(path.resolve())
        resolved = shutil.which(candidate)
        if resolved:
            return resolved
    raise SystemExit(
        "Godot was not found. Add it to PATH, set GODOT_BIN, or pass --godot <path>."
    )


def run(command: List[str], project_root: Path) -> None:
    print("+", subprocess.list2cmdline(command))
    subprocess.run(command, cwd=project_root, check=True)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--godot",
        default=None,
        help="Godot executable path (defaults to GODOT_BIN, godot, or godot4).",
    )
    args = parser.parse_args()

    project_root = Path(__file__).resolve().parents[1]
    godot = find_godot(args.godot)
    export_preset = project_root / "export_presets.cfg"
    if not export_preset.is_file():
        raise SystemExit(f"Missing export presets: {export_preset}")

    output_dir = project_root / "dist" / "windows"
    output_dir.mkdir(parents=True, exist_ok=True)
    executable = output_dir / "Survivor Multiplayer.exe"

    try:
        run(
            [godot, "--headless", "--path", str(project_root), "--editor", "--import"],
            project_root,
        )
        run(
            [
                godot,
                "--headless",
                "--path",
                str(project_root),
                "--export-release",
                EXPORT_PRESET,
                str(executable),
            ],
            project_root,
        )
    except subprocess.CalledProcessError as error:
        print(f"Godot build failed with exit code {error.returncode}.", file=sys.stderr)
        return error.returncode

    package = executable.with_suffix(".pck")
    for output in (executable, package):
        if not output.is_file():
            raise SystemExit(f"Godot did not generate the expected file: {output}")

    steam_source = project_root / "addons" / "godotsteam" / "win64"
    for filename in STEAM_RUNTIME_FILES:
        source = steam_source / filename
        if not source.is_file():
            raise SystemExit(f"Missing Steam runtime file: {source}")
        shutil.copy2(source, output_dir / filename)

    (output_dir / "steam_appid.txt").write_text(APP_ID + "\n", encoding="ascii")
    print(f"Windows build created in {output_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
