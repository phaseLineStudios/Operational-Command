"""Download Poly Haven (CC0) textures and models into the Godot project.

    python tools/fetch_polyhaven.py texture forest_leaves_04 2k src/assets/textures/ground
    python tools/fetch_polyhaven.py model metal_jerrycan_green 2k src/assets/models/props

Textures land as <dest>/<id>/<id>_{diff,nor_gl,arm,disp}_<res>.jpg; models as a glTF with its
textures in <dest>/<id>/. Every download is recorded in src/assets/CREDITS.md.
"""

import json
import pathlib
import sys
import urllib.request

API = "https://api.polyhaven.com"
UA = {"User-Agent": "asset-fetch"}
TEXTURE_MAPS = {"Diffuse": "diff", "nor_gl": "nor_gl", "arm": "arm", "Displacement": "disp"}
CREDITS = pathlib.Path(__file__).resolve().parent.parent / "src" / "assets" / "CREDITS.md"


def _get(url: str) -> bytes:
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA)) as r:
        return r.read()


def _save(url: str, path: pathlib.Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(_get(url))
    print("  ", path)


def texture(asset: str, res: str, dest: pathlib.Path) -> None:
    files = json.loads(_get(f"{API}/files/{asset}"))
    for key, short in TEXTURE_MAPS.items():
        url = files[key][res]["jpg"]["url"]
        _save(url, dest / asset / f"{asset}_{short}_{res}.jpg")


def model(asset: str, res: str, dest: pathlib.Path) -> None:
    gltf = json.loads(_get(f"{API}/files/{asset}"))["gltf"][res]["gltf"]
    _save(gltf["url"], dest / asset / pathlib.Path(gltf["url"]).name)
    for rel, entry in gltf["include"].items():
        _save(entry["url"], dest / asset / rel)


def _credit(asset: str) -> None:
    line = f"- `{asset}`: Poly Haven, CC0, https://polyhaven.com/a/{asset}\n"
    text = CREDITS.read_text(encoding="utf-8") if CREDITS.exists() else "# Asset credits\n\n"
    if line not in text:
        CREDITS.write_text(text + line, encoding="utf-8")


if __name__ == "__main__":
    kind, asset_id, resolution, out = sys.argv[1:5]
    {"texture": texture, "model": model}[kind](asset_id, resolution, pathlib.Path(out))
    _credit(asset_id)
