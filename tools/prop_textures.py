"""Draw the textures of the table props that no scan has: paints recoloured from Poly Haven
scans, paper, typed labels.

    python tools/prop_textures.py card_box     # src/assets/models/card_box/textures/
    python tools/prop_textures.py clock        # src/assets/models/clock/textures/
    python tools/prop_textures.py clipboard    # src/assets/models/clipboard/textures/

Every drawing is seeded, so a rerun gives the same picture. The models that use them are built
by the Blender scripts in tools/blender/.
"""

import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC = pathlib.Path(__file__).resolve().parent.parent / "src"
TEX = SRC / "assets" / "textures" / "props"
MONO = SRC / "assets" / "fonts" / "ibm_plex_mono" / "IBMPlexMono-Medium.ttf"
SANS = SRC / "assets" / "fonts" / "ibm_plex_sans_condensed" / "IBMPlexSansCondensed-Medium.ttf"


def _linear(a: np.ndarray) -> np.ndarray:
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def _srgb(a: np.ndarray) -> np.ndarray:
    a = np.clip(a, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)


def repaint(scan: pathlib.Path, paint: tuple, out: pathlib.Path, contrast: float = 1.0) -> None:
    """The scan's light and dark (wear, grime, scratches) in another paint colour."""
    a = np.asarray(Image.open(scan).convert("RGB")).astype(np.float32) / 255
    lum = _linear(a) @ np.array([0.2126, 0.7152, 0.0722])
    rel = (lum / np.median(lum)) ** contrast
    col = _linear(np.array(paint) / 255) * rel[..., None]
    Image.fromarray((_srgb(col) * 255).astype(np.uint8)).save(out)


def paper(size: tuple, tint: tuple, seed: int) -> np.ndarray:
    """Card stock: fibres, a little mottling, linear float RGB."""
    rng = np.random.default_rng(seed)
    w, h = size

    def blur(r):
        n = Image.fromarray((rng.random((h, w)) * 255).astype(np.uint8))
        b = np.asarray(n.filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255
        return (b - b.mean()) / (b.std() + 1e-6)

    tone = 1.0 + 0.025 * blur(18) + 0.015 * blur(3) + 0.02 * blur(0.6)
    return _linear(np.array(tint) / 255) * tone[..., None]


def typed(img: Image.Image, xy: tuple, text: str, px: int, ink=(30, 30, 34), seed: int = 0) -> None:
    """Typewriter text: each letter a little off its line and unevenly inked."""
    rng = np.random.default_rng(seed)
    font = ImageFont.truetype(str(MONO), px)
    layer = Image.new("L", img.size, 0)
    d = ImageDraw.Draw(layer)
    x, y = xy
    for ch in text:
        d.text((x + rng.normal(0, px * 0.015), y + rng.normal(0, px * 0.03)), ch, font=font,
               fill=int(255 * rng.uniform(0.75, 1.0)))
        x += px * 0.6
    layer = layer.filter(ImageFilter.GaussianBlur(px * 0.012))
    base = np.asarray(img).astype(np.float32)
    a = np.asarray(layer).astype(np.float32)[..., None] / 255
    out = base * (1 - a * 0.9) + np.array(ink, np.float32) * a * 0.9
    img.paste(Image.fromarray(out.astype(np.uint8)))


def card_box(out: pathlib.Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    scan = TEX / "blue_metal_plate" / "blue_metal_plate_diff_1k.jpg"
    # government office grey, a little green
    repaint(scan, (112, 117, 110), out / "steel_diff.png", contrast=0.8)
    # the label card in the front holder
    lab = Image.fromarray((_srgb(paper((512, 160), (226, 214, 184), 3)) * 255).astype(np.uint8))
    typed(lab, (38, 46), "UNIT COUNTERS", 52, seed=4)
    lab.save(out / "label_diff.png")
    # index cards: buff card, a red head rule and blue lines; the atlas holds 4 variants down
    w, h = 512, 320
    atlas = Image.new("RGB", (w, h * 4))
    for k in range(4):
        tint = [(236, 230, 214), (232, 224, 204), (238, 234, 222), (228, 220, 198)][k]
        card = Image.fromarray((_srgb(paper((w, h), tint, 10 + k)) * 255).astype(np.uint8))
        d = ImageDraw.Draw(card)
        d.line([(0, 52), (w, 52)], fill=(196, 92, 92), width=3)
        for y in range(84, h, 26):
            d.line([(0, y), (w, y)], fill=(150, 176, 206), width=2)
        atlas.paste(card, (0, k * h))
    atlas.save(out / "cards_diff.png")
    # divider tabs: coloured pressboard with a typed label, 8 tabs in a 2 x 4 grid
    names = ["HQ", "A TRP", "B TRP", "C TRP", "ARTY", "ENGR", "SPT", "RESV"]
    boards = [(176, 150, 104), (150, 64, 56), (70, 92, 120), (84, 110, 72)]
    tw, th = 256, 96
    tabs = Image.new("RGB", (tw * 2, th * 4))
    for i, name in enumerate(names):
        col = boards[i % 4]
        t = Image.fromarray((_srgb(paper((tw, th), col, 30 + i)) * 255).astype(np.uint8))
        d = ImageDraw.Draw(t)
        # a white label strip on the tab, typed
        d.rectangle([24, 22, tw - 24, th - 22], fill=(232, 228, 214))
        typed(t, (40, 26), name, 40, seed=40 + i)
        tabs.paste(t, ((i % 2) * tw, (i // 2) * th))
    tabs.save(out / "tabs_diff.png")
    # pressboard dividers below the tabs: plain board colours, 4 strips
    board = Image.new("RGB", (64, 256))
    for k, col in enumerate(boards):
        strip = Image.fromarray((_srgb(paper((64, 64), col, 50 + k)) * 255).astype(np.uint8))
        board.paste(strip, (0, k * 64))
    board.save(out / "board_diff.png")
    for f in sorted(out.glob("*.png")):
        print("  ", f)


def clock(out: pathlib.Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    # moulded plastic: a fine stipple as a normal map
    rng = np.random.default_rng(7)
    n = Image.fromarray((rng.random((512, 512)) * 255).astype(np.uint8))
    hgt = np.asarray(n.filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255
    dx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * 6
    dy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * 6
    nor = np.dstack([-dx, dy, np.ones_like(dx)])
    nor /= np.linalg.norm(nor, axis=2, keepdims=True)
    Image.fromarray(((nor * 0.5 + 0.5) * 255).astype(np.uint8)).save(out / "plastic_nor.png")
    # printed legends, white on clear: the top row names the buttons (on the lid), the bottom
    # row runs along the plinth under the window
    img = Image.new("RGBA", (1024, 192), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    font = ImageFont.truetype(str(SANS), 64)
    for i, word in enumerate(["HOLD", "RUN", "FAST"]):
        w = d.textlength(word, font=font)
        d.text((i * 341 + (341 - w) / 2, 8), word, font=font, fill=(222, 220, 210, 255))
    small = ImageFont.truetype(str(SANS), 58)
    for x, word in [(30, "MISSION ELAPSED TIME"), (790, "MIN : SEC")]:
        d.text((x, 108), word, font=small, fill=(196, 194, 186, 255))
    img.filter(ImageFilter.GaussianBlur(0.6)).save(out / "legend.png")
    for f in sorted(out.glob("*.png")):
        print("  ", f)


def clipboard(out: pathlib.Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(11)
    w = h = 1024

    def noise(r, sx=1.0):
        n = Image.fromarray((rng.random((h, w)) * 255).astype(np.uint8))
        if sx != 1.0:  # fibres: stretched along one axis
            n = n.resize((int(w / sx), h)).resize((w, h), Image.BICUBIC)
        b = np.asarray(n.filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255
        return (b - b.mean()) / (b.std() + 1e-6)

    # hardboard: smooth brown face with fine fibre streaks, darker blotches, handled shine worn
    tone = 1.0 + 0.05 * noise(40) + 0.035 * noise(1.5, 6.0) + 0.02 * noise(0.7)
    col = _linear(np.array((118, 78, 46)) / 255) * tone[..., None]
    Image.fromarray((_srgb(col) * 255).astype(np.uint8)).save(out / "board_diff.png")
    # paper under the top sheet: plain office paper
    img = Image.fromarray((_srgb(paper((256, 256), (236, 234, 226), 12)) * 255).astype(np.uint8))
    img.save(out / "paper_diff.png")
    for f in sorted(out.glob("*.png")):
        print("  ", f)


if __name__ == "__main__":
    jobs = {
        "card_box": lambda: card_box(SRC / "assets" / "models" / "card_box" / "textures"),
        "clock": lambda: clock(SRC / "assets" / "models" / "clock" / "textures"),
        "clipboard": lambda: clipboard(SRC / "assets" / "models" / "clipboard" / "textures"),
    }
    for job in sys.argv[1:] or jobs:
        jobs[job]()
