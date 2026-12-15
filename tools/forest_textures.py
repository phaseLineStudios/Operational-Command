"""Draw the outdoor textures that no photo source has, and finish the far-tree pictures.

    python tools/forest_textures.py net      # src/assets/textures/props/camo_net.png
    python tools/forest_textures.py mask     # src/ui/table/environment/trample_mask.png
    python tools/forest_textures.py branch   # src/assets/models/trees/spruce/spruce_branch.png
    python tools/forest_textures.py grass    # src/assets/models/trees/spruce/grass_tuft.png
    python tools/forest_textures.py bleed    # *_impostor_raw.png -> *_impostor.png (spruce folder)

Every drawing is seeded, so a rerun gives the same picture. Run `bleed` after
tools/forest_generator.gd: it fills the transparent texels of each far-tree picture with the
colour next to them (else mipmaps fringe the tree dark) and deletes the raw picture.
"""

import math
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC = pathlib.Path(__file__).resolve().parent.parent / "src"
SPRUCE = SRC / "assets" / "models" / "trees" / "spruce"


def bleed(rgba: np.ndarray, background: tuple) -> np.ndarray:
    """Spread colour into transparent texels, alpha kept, so filtering never pulls in black."""
    rgb, al = rgba[..., :3], rgba[..., 3:] / 255
    fill = rgb.copy()
    filled = al[..., 0] > 0.5
    pm = rgb * al
    for r in [2, 6, 16, 40]:
        bp = np.asarray(Image.fromarray(pm.astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)))
        alpha8 = Image.fromarray((al[..., 0] * 255).astype(np.uint8))
        ba = np.asarray(alpha8.filter(ImageFilter.GaussianBlur(r))).astype(np.float32)[..., None]
        ba /= 255
        take = (~filled) & (ba[..., 0] > 0.003)
        fill[take] = (bp.astype(np.float32) / np.maximum(ba, 1e-4))[take]
        filled |= take
    fill[~filled] = background
    return np.dstack([np.clip(fill, 0, 255), rgba[..., 3]]).astype(np.uint8)


def camo_net(path: pathlib.Path) -> None:
    """Woodland net, 1024 px = 2 m, tiling: blotches, and garnish slits cut open at random."""
    n = 1024
    rng = np.random.default_rng(1983)

    def tiled_noise(blur: float) -> np.ndarray:
        a = rng.random((n, n)).astype(np.float32)
        big = Image.fromarray((np.tile(a, (3, 3)) * 255).astype(np.uint8))
        b = np.asarray(big.filter(ImageFilter.GaussianBlur(blur))).astype(np.float32)
        b = b[n : 2 * n, n : 2 * n]
        return (b - b.mean()) / b.std()

    n1 = tiled_noise(40) + 0.35 * tiled_noise(10)
    n2 = tiled_noise(55) + 0.3 * tiled_noise(12)
    rgb = np.zeros((n, n, 3), np.float32) + (46, 54, 34)
    rgb[n1 > 0.45] = (70, 56, 40)
    rgb[n2 > 0.7] = (24, 24, 20)
    rgb[n1 < -0.55] = (32, 38, 26)
    rgb *= (1.0 + 0.1 * tiled_noise(2))[..., None]
    alpha = Image.new("L", (n, n), 255)
    d = ImageDraw.Draw(alpha)

    def blob(cx, cy, rx, ry, ang, pts=7):
        out = []
        for t in np.linspace(0, 2 * math.pi, pts + 1)[:-1]:
            k = rng.uniform(0.7, 1.15)
            x, y = math.cos(t) * rx * k, math.sin(t) * ry * k
            out.append(
                (cx + x * math.cos(ang) - y * math.sin(ang), cy + x * math.sin(ang) + y * math.cos(ang))
            )
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                d.polygon([(x + ox, y + oy) for x, y in out], fill=0)

    for _ in range(520):
        cx, cy = rng.uniform(0, n, 2)
        blob(cx, cy, rng.uniform(7, 18), rng.uniform(3, 8), rng.uniform(-0.6, 0.6))
    for _ in range(22):
        cx, cy = rng.uniform(0, n, 2)
        blob(cx, cy, rng.uniform(18, 40), rng.uniform(12, 30), rng.uniform(0, math.pi), 9)
    a = np.asarray(alpha)
    img = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), a])
    Image.fromarray(img, "RGBA").save(path)


def trample_mask(path: pathlib.Path) -> None:
    """Red = trodden ground over world x -60..60, z -40..0 (ground.gdshader's trample_rect)."""
    x0, z0, w_m, d_m, px = -60.0, -40.0, 120.0, 40.0, 12.8
    w, h = int(w_m * px), int(d_m * px)
    x, z = np.meshgrid(x0 + (np.arange(w) + 0.5) / px, z0 + (np.arange(h) + 0.5) / px)
    rng = np.random.default_rng(7)

    def noise(scale_px):
        r = Image.fromarray((rng.random((h, w)) * 255).astype(np.uint8))
        a = np.asarray(r.filter(ImageFilter.GaussianBlur(scale_px))).astype(np.float32)
        return (a - a.mean()) / (a.std() + 1e-6)

    edge = noise(14) * 0.55 + noise(3) * 0.3

    def soft(dist, width):
        return np.clip(0.5 - (dist - width) / 0.5 + edge, 0, 1)

    def seg(a, b):
        ax, az = a
        bx, bz = b
        vx, vz = bx - ax, bz - az
        t = np.clip(((x - ax) * vx + (z - az) * vz) / (vx * vx + vz * vz), 0, 1)
        return np.hypot(x - (ax + t * vx), z - (az + t * vz))

    # the patch at the door, and paths to the supplies, the antenna and the lane
    m = soft(np.hypot(x / 2.1, (z + 3.0) / 1.5), 1.0) * 0.9
    paths = [
        ((-0.5, -3.5), (-2.0, -5.9), 0.35),
        ((-0.2, -4.0), (-0.8, -9.0), 0.28),
        ((-0.8, -9.0), (0.4, -12.2), 0.3),
    ]
    for a, b, wd in paths:
        m = np.maximum(m, soft(seg(a, b), wd) * 0.7)
    m = np.maximum(m, soft(np.hypot(x + 2.4, z + 6.4), 1.0) * 0.6)
    lane_z = -13.0 + 0.35 * np.sin(x / 9.0) + 0.2 * np.sin(x / 3.7 + 1.0)
    off = z - lane_z
    ruts = np.maximum(soft(np.abs(off - 0.8), 0.25), soft(np.abs(off + 0.8), 0.25))
    lane = np.maximum(ruts * 0.95, soft(np.abs(off), 1.4) * 0.45) * np.clip((58 - np.abs(x)) / 6, 0, 1)
    m = np.clip(np.maximum(m, lane), 0, 1)
    Image.fromarray((m * 255).astype(np.uint8)).save(path)


def spruce_branch(path: pathlib.Path) -> None:
    """One spruce branch seen from above: trunk end at the left, needles on drooping twigs."""
    w, h, s = 1024, 512, 3
    img = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(11)

    def col(dark=0.0):
        base = np.array([44, 58, 34]) * rng.uniform(0.75, 1.15) * (1 - dark)
        base[0] += rng.uniform(-4, 6)
        return tuple(int(c) for c in np.clip(base, 0, 255)) + (255,)

    def twig(x0, y0, ang, length, width, depth):
        pts = []
        x, y = x0, y0
        steps = max(int(length / (6 * s)), 2)
        for i in range(steps + 1):
            t = i / steps
            a = ang + 0.25 * t * (1 if depth % 2 else -1)
            pts.append((x, y))
            x += math.cos(a) * length / steps
            y += math.sin(a) * length / steps
        for (px, py), t in zip(pts, np.linspace(0, 1, len(pts))):
            count = int(5 - 2 * t) if depth else 3
            for _ in range(count):
                for side in (-1, 1):
                    na = ang + side * rng.uniform(0.6, 1.2)
                    nl = (14 if depth else 18) * s * rng.uniform(0.7, 1.1) * (1 - 0.4 * t)
                    ox, oy = px + rng.uniform(-3, 3) * s, py + rng.uniform(-3, 3) * s
                    d.line(
                        [(ox, oy), (ox + math.cos(na) * nl, oy + math.sin(na) * nl)],
                        fill=col(0.25 * rng.random()),
                        width=int(2.2 * s),
                    )
        d.line(pts, fill=(62, 48, 36, 255), width=int(width))
        return pts

    mid = h * s / 2
    main = twig(0, mid, 0.0, w * s * 0.97, 7 * s, 0)
    for i, (px, py) in enumerate(main[2:-1]):
        t = i / len(main)
        for side in (-1, 1):
            if rng.random() < 0.85:
                length = (h * s * 0.45) * (1 - 0.55 * t) * rng.uniform(0.7, 1.05)
                twig(px, py, side * rng.uniform(0.55, 0.95), length, 3 * s, 1)
    img = img.resize((w, h), Image.LANCZOS)
    Image.fromarray(bleed(np.asarray(img).astype(np.float32), (40, 52, 30)), "RGBA").save(path)


def grass_tuft(path: pathlib.Path) -> None:
    """A tuft of wavy hair-grass, green with some dry blades, rooted along the bottom edge."""
    w, h, s = 512, 256, 3
    img = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(5)
    for _ in range(260):
        x0 = w * s * (0.5 + rng.normal(0, 0.17))
        y0 = h * s
        lean = rng.normal(0, 0.45)
        length = h * s * rng.uniform(0.35, 0.95)
        pts = []
        for t in np.linspace(0, 1, 12):
            pts.append(
                (
                    x0 + math.sin(lean) * length * t + lean * length * 0.35 * t * t,
                    y0 - math.cos(lean) * length * t + abs(lean) * length * 0.3 * t * t,
                )
            )
        g = rng.uniform(0.7, 1.15)
        dry = rng.random() < 0.3
        c = (np.array([118, 112, 62]) if dry else np.array([78, 96, 44])) * g
        for j in range(len(pts) - 1):
            width = max(1, int((2.6 * s) * (1 - j / len(pts))))
            shade = 0.6 + 0.4 * j / len(pts)
            fill = tuple(int(v) for v in np.clip(c * shade, 0, 255)) + (255,)
            d.line([pts[j], pts[j + 1]], fill=fill, width=width)
    img = img.resize((w, h), Image.LANCZOS)
    Image.fromarray(bleed(np.asarray(img).astype(np.float32), (80, 90, 45)), "RGBA").save(path)


def bleed_impostors(folder: pathlib.Path) -> None:
    for raw in sorted(folder.glob("*_impostor_raw.png")):
        rgba = np.asarray(Image.open(raw).convert("RGBA")).astype(np.float32)
        out = raw.with_name(raw.name.replace("_impostor_raw", "_impostor"))
        Image.fromarray(bleed(rgba, (40, 52, 30)), "RGBA").save(out)
        raw.unlink()
        pathlib.Path(str(raw) + ".import").unlink(missing_ok=True)
        print("  ", out)


if __name__ == "__main__":
    jobs = {
        "net": lambda: camo_net(SRC / "assets" / "textures" / "props" / "camo_net.png"),
        "mask": lambda: trample_mask(SRC / "ui" / "table" / "environment" / "trample_mask.png"),
        "branch": lambda: spruce_branch(SPRUCE / "spruce_branch.png"),
        "grass": lambda: grass_tuft(SPRUCE / "grass_tuft.png"),
        "bleed": lambda: bleed_impostors(SPRUCE),
    }
    for job in sys.argv[1:] or jobs:
        jobs[job]()
