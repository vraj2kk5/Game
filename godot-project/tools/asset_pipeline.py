from __future__ import annotations

import hashlib
import json
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ASSET_ROOT = ROOT / "assets"
SUPPORTED = {".glb", ".gltf", ".hdr", ".png", ".jpg", ".jpeg", ".ogg", ".wav"}
VEHICLE_MODELS = {
    "coupe72_sports.glb": "coupe",
    "suv90_cc0.glb": "suv",
    "evsedan24_everyday.glb": "evsedan",
}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.digest().hex()


def validate_asset(path: Path) -> dict:
    errors = []
    if path.suffix.lower() == ".glb":
        errors.extend(validate_glb(path))
    result = {
        "path": str(path.relative_to(ROOT)).replace("\\", "/"),
        "size": path.stat().st_size,
        "sha256": sha256(path),
        "extension": path.suffix.lower(),
        "valid": path.suffix.lower() in SUPPORTED and path.stat().st_size > 0 and not errors,
    }
    if errors:
        result["errors"] = errors
    return result


def validate_glb(path: Path) -> list[str]:
    errors = []
    data = path.read_bytes()
    if len(data) < 20:
        return ["GLB header or JSON chunk is truncated."]
    magic, version, total_length = struct.unpack_from("<4sII", data)
    if magic != b"glTF" or version != 2 or total_length != len(data):
        return ["Invalid GLB magic, version, or declared file length."]
    json_length, json_type = struct.unpack_from("<II", data, 12)
    if json_type != 0x4E4F534A or 20 + json_length > len(data):
        return ["GLB does not begin with a valid JSON chunk."]
    try:
        document = json.loads(data[20 : 20 + json_length].decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as error:
        return [f"GLB JSON chunk cannot be parsed: {error}"]
    if not isinstance(document, dict) or not isinstance(document.get("asset"), dict):
        return ["GLB is missing its asset metadata."]

    prefix = VEHICLE_MODELS.get(path.name)
    if prefix is None:
        return errors
    if document["asset"].get("copyright") != "CC0-1.0":
        errors.append("Vehicle GLB metadata does not declare CC0-1.0.")
    node_names = {node.get("name") for node in document.get("nodes", [])}
    required_nodes = {
        f"{prefix}.wheel.front.left",
        f"{prefix}.wheel.front.right",
        f"{prefix}.wheel.rear.left",
        f"{prefix}.wheel.rear.right",
        f"{prefix}.wheel.front.left.steer",
        f"{prefix}.wheel.front.right.steer",
        f"{prefix}.steering",
        f"{prefix}.needle.speed",
        f"{prefix}.interior",
    }
    missing_nodes = sorted(required_nodes - node_names)
    if missing_nodes:
        errors.append("Vehicle GLB is missing interactive nodes: " + ", ".join(missing_nodes))
    material_names = {material.get("name") for material in document.get("materials", [])}
    if f"{prefix}.paint" not in material_names:
        errors.append(f"Vehicle GLB is missing its named paint material {prefix}.paint.")
    return errors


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
    invalid_assets = [asset for asset in report["assets"] if not asset["valid"]]
    for asset in invalid_assets:
        for error in asset.get("errors", []):
            print(f"INVALID {asset['path']}: {error}")
    return 0 if all(asset["valid"] for asset in report["assets"]) else 1


if __name__ == "__main__":
    raise SystemExit(main())
