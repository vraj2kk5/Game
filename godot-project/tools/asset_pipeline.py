from __future__ import annotations

import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ASSET_ROOT = ROOT / "assets"
SUPPORTED = {".glb", ".gltf", ".hdr", ".png", ".jpg", ".jpeg", ".ogg", ".wav"}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.digest().hex()


def validate_asset(path: Path) -> dict:
    result = {
        "path": str(path.relative_to(ROOT)).replace("\\", "/"),
        "size": path.stat().st_size,
        "sha256": sha256(path),
        "extension": path.suffix.lower(),
        "valid": path.suffix.lower() in SUPPORTED and path.stat().st_size > 0,
    }
    return result


def main() -> int:
    files = sorted(
        path
        for path in ASSET_ROOT.rglob("*")
        if path.is_file()
        and path.suffix.lower() in SUPPORTED
        and ".godot" not in path.parts
    )
    report = {
        "asset_count": len(files),
        "assets": [validate_asset(path) for path in files],
    }
    output = ROOT / "tools" / "asset_validation.json"
    output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"Validated {len(files)} assets -> {output.relative_to(ROOT)}")
    return 0 if all(asset["valid"] for asset in report["assets"]) else 1


if __name__ == "__main__":
    raise SystemExit(main())
