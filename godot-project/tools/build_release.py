#!/usr/bin/env python3
"""Build and verify an offline APEX HORIZON release using a locally installed Godot.

Use matching export templates for the selected editor. Pack-only mode is a
development check, never a replacement for an existing Windows executable.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

PROJECT = Path(__file__).resolve().parents[1]
ROOT = PROJECT.parent
TESTS = [
    "powertrain_validation", "powertrain_integration", "cockpit_validation",
    "audio_validation", "road_network_validation", "service_validation",
    "traffic_validation", "service_access_validation", "district_traffic_validation",
    "damage_validation", "mission_validation", "network_traffic_validation", "graphics_validation", "validation",
]


def run(args, log, *, env=None, timeout=600, required=None):
    print(f"Running: {' '.join(map(str, args))}", flush=True)
    with log.open("w", encoding="utf-8") as f:
        result = subprocess.run([str(v) for v in args], stdout=f, stderr=subprocess.STDOUT,
                                env=env, timeout=timeout)
    output = log.read_text(encoding="utf-8", errors="replace")
    error = re.search(r"(?m)(?:SCRIPT ERROR:|Parse Error:|^ERROR:|^FAIL:)", output)
    failure = re.search(r"(?m)\b[1-9][0-9]* failures\b|SCENE_VALIDATION_FAIL", output)
    if result.returncode or error or failure or (required and not re.search(required, output)):
        raise RuntimeError(f"Failed: {log}\n{output[-4000:]}")
    print(f"PASS: {log.name}", flush=True)
    return output


def isolated_env(folder):
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        path = folder / key
        path.mkdir(parents=True, exist_ok=True)
        env[key] = str(path)
    return env


def sha256(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=shutil.which("godot") or shutil.which("godot4"))
    parser.add_argument("--output", type=Path, default=ROOT / "release" / "apex-windows")
    parser.add_argument("--pack-only", action="store_true", help="Validate resource export, no executable")
    parser.add_argument("--validate-only", action="store_true", help="Import and run all validation without export")
    parser.add_argument("--skip-tests", action="store_true", help="Local export diagnostic only; marks manifest unverified")
    args = parser.parse_args()
    if not args.godot:
        parser.error("Specify the Godot console editor path with --godot.")
    godot = str(Path(args.godot).resolve()) if Path(args.godot).is_file() else args.godot
    version = subprocess.check_output([godot, "--version"], text=True).strip()
    if not version.startswith("4."):
        parser.error("A Godot 4 editor is required.")
    if args.skip_tests and args.validate_only:
        parser.error("--skip-tests cannot be used with --validate-only.")
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    # A failed build must never retain a previous successful release manifest.
    (out / "build-manifest.json").unlink(missing_ok=True)
    logs = out / "logs"
    logs.mkdir(exist_ok=True)
    commit = subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True).strip()
    cmd = [godot, "--headless", "--path", str(PROJECT)]
    # Tests deliberately exercise save recovery; keep them away from user saves.
    with tempfile.TemporaryDirectory(prefix="apex-verification-") as temp:
        tmp = Path(temp)
        run(cmd + ["--editor", "--import"], logs / "import.log", timeout=420)
        if not args.skip_tests:
            for test in TESTS:
                marker = r"SCENE_VALIDATION_PASS" if test == "validation" else r"(?:PASS:|0 failures)"
                run(cmd + ["--script", f"res://tests/run_{test}.gd"], logs / f"{test}.log",
                    env=isolated_env(tmp / test), required=marker)
            run(cmd + ["--quit-after", "180"], logs / "source-launch.log",
                env=isolated_env(tmp / "source-launch"))
        if args.validate_only:
            print("All source validations passed.")
            return
        target = out / ("APEX-HORIZON.pck" if args.pack_only else "APEX-HORIZON.exe")
        pack = out / "APEX-HORIZON.pck"
        target.unlink(missing_ok=True)
        pack.unlink(missing_ok=True)
        if args.pack_only:
            run(cmd + ["--export-pack", "Windows Desktop", str(target)], logs / "export.log")
        else:
            run(cmd + ["--export-release", "Windows Desktop", str(target)], logs / "export.log")
            if not target.is_file() or target.stat().st_size < 1024 * 1024:
                raise RuntimeError("Windows executable was not generated.")
        if not pack.is_file() or pack.stat().st_size < 1024 * 1024:
            raise RuntimeError("Resource pack was not generated.")
        # Verify the produced pack with the exact editor used for its export.
        run([godot, "--headless", "--main-pack", str(pack), "--quit-after", "180"],
            logs / "pack-launch.log", env=isolated_env(tmp / "pack-launch"))
        # A native Windows runner can additionally check the actual exported EXE.
        native_launch = False
        if os.name == "nt" and not args.pack_only:
            run([str(target), "--headless", "--quit-after", "180"], logs / "exe-launch.log",
                env=isolated_env(tmp / "exe-launch"))
            native_launch = True
        files = [pack] if args.pack_only else [target, pack]
        if not args.pack_only:
            for name in ("RUN-GRAPHICAL-QA.cmd", "RUN-GRAPHICAL-QA.ps1"):
                dest = out / name
                shutil.copyfile(PROJECT / "tools" / name, dest)
                files.append(dest)
        manifest = {
            "source_commit": commit, "godot_version": version, "pack_only": args.pack_only,
            "source_tests_passed": not args.skip_tests, "pack_headless_launch": True,
            "native_windows_headless_launch": native_launch, "graphical_validation": False,
            "files": [{"name": p.name, "bytes": p.stat().st_size, "sha256": sha256(p)} for p in files],
        }
        (out / "build-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, subprocess.SubprocessError) as ex:
        print(f"RELEASE_FAILED: {ex}", file=sys.stderr)
        sys.exit(1)
