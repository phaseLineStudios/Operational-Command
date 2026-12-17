"""Draw the textures of the table props that no scan has: paints recoloured from Poly Haven
scans, paper, typed labels.

    python tools/prop_textures.py card_box     # src/assets/models/card_box/textures/
    python tools/prop_textures.py clock        # src/assets/models/clock/textures/
    python tools/prop_textures.py clipboard    # src/assets/models/clipboard/textures/
    python tools/prop_textures.py stationery   # src/assets/models/stationery/textures/
    python tools/prop_textures.py manual       # src/assets/models/field_manual/textures/
    python tools/prop_textures.py table        # src/assets/models/table/textures/
    python tools/prop_textures.py documents    # src/assets/textures/paper/
    python tools/prop_textures.py field_kit    # src/assets/models/field_kit/textures/
    python tools/prop_textures.py map_paper    # src/assets/textures/map_paper/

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
    """The plain office paper under the clipboard's top page (the board itself is a scan)."""
    out.mkdir(parents=True, exist_ok=True)
    img = Image.fromarray((_srgb(paper((256, 256), (236, 234, 226), 12)) * 255).astype(np.uint8))
    img.save(out / "paper_diff.png")
    print("  ", out / "paper_diff.png")


def _pencil(paper_col, ink, name, seed):
    """Paper wrap of a grease pencil, u around, v along (tip at v = 1): the spiral tear line,
    the pull string's groove, and the maker's print running along it."""
    w, h = 256, 1024
    base = paper((w, h), paper_col, seed)
    img = Image.fromarray((_srgb(base) * 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    # the tear line: the wrap is cut in a helix, 4 turns over the length
    shade = tuple(int(c * 0.35) for c in paper_col)
    light = tuple(min(255, int(c * 1.5 + 30)) for c in paper_col)
    for k in range(-1, 6):
        x0, y0 = 0, h * k / 4.5
        d.line([(x0, y0), (w, y0 + h / 4.5)], fill=shade, width=4)
        d.line([(x0, y0 + 5), (w, y0 + 5 + h / 4.5)], fill=light, width=2)
    d.line([(w * 0.72, 0), (w * 0.72, h)], fill=shade, width=2)  # the string under the wrap
    font = ImageFont.truetype(str(SANS), 30)
    txt = Image.new("L", (h, w), 0)
    td = ImageDraw.Draw(txt)
    td.text((90, 100), f"GREASE PENCIL  {name}", font=font, fill=255)
    td.text((90, 136), "PULL STRING - PEEL", font=font, fill=255)
    a = np.asarray(txt.rotate(90, expand=True)).astype(np.float32)[..., None] / 255
    arr = np.asarray(img).astype(np.float32)
    arr = arr * (1 - a * 0.85) + np.array(ink, np.float32) * a * 0.85
    return Image.fromarray(arr.astype(np.uint8))


def stationery(out: pathlib.Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    for name, col, ink, seed in [("BLACK", (34, 34, 36), (210, 206, 196), 60),
                                 ("BLUE", (36, 64, 132), (226, 224, 214), 61),
                                 ("RED", (150, 34, 30), (232, 226, 214), 62)]:
        _pencil(col, ink, name, seed).save(out / f"pencil_{name.lower()}.png")
    # pink rubber: fine pores, grey graphite smudges worn in at the bevelled ends
    rng = np.random.default_rng(70)
    w, h = 512, 512
    n = Image.fromarray((rng.random((h, w)) * 255).astype(np.uint8))
    fine = np.asarray(n.filter(ImageFilter.GaussianBlur(0.8))).astype(np.float32) / 255
    blot = np.asarray(Image.fromarray((rng.random((h, w)) * 255).astype(np.uint8))
                      .filter(ImageFilter.GaussianBlur(30))).astype(np.float32) / 255
    col = _linear(np.array((226, 128, 132)) / 255) * (0.95 + 0.1 * fine)[..., None]
    yy = np.linspace(0, 1, h)[:, None]
    smudge = np.clip((np.abs(yy - 0.5) * 2 - 0.72) * 4, 0, 1) * np.clip(blot * 2 - 0.4, 0, 1)
    grey = _linear(np.array((110, 98, 104)) / 255)
    col = col * (1 - smudge[..., None] * 0.7) + grey * smudge[..., None] * 0.7
    Image.fromarray((_srgb(col) * 255).astype(np.uint8)).save(out / "eraser_diff.png")
    _protractor().save(out / "protractor.png")
    for f in sorted(out.glob("*.png")):
        print("  ", f)


def _protractor() -> Image.Image:
    """Print of a military coordinate scale and protractor on clear plastic (alpha = ink): a mil
    and degree ring round the centre cross, 1:25 000 and 1:50 000 coordinate scales in the lower
    corners. Drawn for the player's distance: the 10 cm plate is ~400 px on a 4K screen, so lines
    are 8+ px here (1.5+ px there) and the marks are coarse."""
    px = 2048
    img = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ink = (10, 10, 10, 255)
    c = px / 2
    f_s = ImageFont.truetype(str(SANS), 76)
    f_m = ImageFont.truetype(str(SANS), 104)
    f_t = ImageFont.truetype(str(SANS), 64)
    d.rectangle([12, 12, px - 12, px - 12], outline=ink, width=12)
    r_out, r_deg = 800, 550

    def tick(r, a, ln, width):
        d.line([(c + r * np.cos(a), c + r * np.sin(a)),
                (c + (r - ln) * np.cos(a), c + (r - ln) * np.sin(a))], fill=ink, width=width)

    d.ellipse([c - r_out, c - r_out, c + r_out, c + r_out], outline=ink, width=12)
    d.ellipse([c - r_deg, c - r_deg, c + r_deg, c + r_deg], outline=ink, width=10)
    for m in range(0, 6400, 100):  # mils, outer ring: 100 mil ticks, numbered every 800
        a = np.radians(m * 360 / 6400 - 90)
        tick(r_out, a, 90 if m % 400 == 0 else 45, 10 if m % 400 == 0 else 7)
        if m % 800 == 0:
            rx, ry = c + (r_out - 155) * np.cos(a), c + (r_out - 155) * np.sin(a)
            d.text((rx, ry), str(m // 100), font=f_m, fill=ink, anchor="mm")
    for g in range(0, 360, 10):  # degrees, inner ring: 10 degree ticks, numbered every 90
        a = np.radians(g - 90)
        tick(r_deg, a, 60 if g % 30 == 0 else 30, 8)
        if g % 90 == 0:
            rx, ry = c + (r_deg - 110) * np.cos(a), c + (r_deg - 110) * np.sin(a)
            d.text((rx, ry), str(g), font=f_s, fill=ink, anchor="mm")
    d.line([(c - 150, c), (c + 150, c)], fill=ink, width=10)
    d.line([(c, c - 150), (c, c + 150)], fill=ink, width=10)
    # coordinate scales: an L of 1000 m with 100 m ticks, its corner in each lower corner
    for corner, label in [((70, px - 70), "1:25 000"), ((px - 70, px - 70), "1:50 000")]:
        x0, y0 = corner
        sx = 1 if x0 < c else -1
        span = 420
        d.line([(x0, y0), (x0 + sx * span, y0)], fill=ink, width=12)
        d.line([(x0, y0), (x0, y0 - span)], fill=ink, width=12)
        for k in range(11):
            ln = 60 if k % 5 == 0 else 32
            xk = x0 + sx * span * k / 10
            d.line([(xk, y0), (xk, y0 - ln)], fill=ink, width=8)
            yk = y0 - span * k / 10
            d.line([(x0, yk), (x0 + sx * ln, yk)], fill=ink, width=8)
        d.text((x0 + sx * 190, y0 - 120), label, font=f_t, fill=ink, anchor="mm")
    d.text((c, 80), "COORDINATE SCALE AND PROTRACTOR", font=f_t, fill=ink, anchor="mm")
    d.text((c, c + 230), "MILS x100", font=f_t, fill=ink, anchor="mm")
    return img


def manual(out: pathlib.Path) -> None:
    """FM 22-100's cover from the scan (fm22-100_scan.png, its lower left block), worn: grime
    toward the edges, rubbed corners, a faint mug ring; the plain back and the page edges."""
    scan = np.asarray(Image.open(out / "fm22-100_scan.png").convert("RGB")).astype(np.float32)
    cover = _linear(scan[410:1021, 0:478] / 255)
    h, w = cover.shape[:2]
    rng = np.random.default_rng(83)

    def blot(r):
        n = Image.fromarray((rng.random((h, w)) * 255).astype(np.uint8))
        b = np.asarray(n.filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255
        return (b - b.mean()) / (b.std() + 1e-6)

    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)).astype(np.float32)
    grime = np.clip(1 - edge / 22, 0, 1) ** 1.5 * (0.8 + 0.2 * np.clip(blot(18), -1, 1))
    tone = 1 - 0.16 * grime - 0.03 * blot(25) - 0.015 * blot(1.5)
    ring_c = (w * 0.68, h * 0.3)
    d = np.hypot(xx - ring_c[0], yy - ring_c[1])
    ring = np.exp(-((d - 70) / 3.0) ** 2) * 0.12 + (d < 70) * 0.025
    stain = _linear(np.array((150, 110, 70)) / 255)
    col = cover * tone[..., None]
    col = col * (1 - ring[..., None]) + stain * ring[..., None] * col.mean()
    Image.fromarray((_srgb(col) * 255).astype(np.uint8)).save(out / "cover_diff.png")
    back = _linear(np.median(scan[410:1021, 0:478].reshape(-1, 3), axis=0) / 255)
    Image.fromarray((_srgb(back * tone[..., None]) * 255).astype(np.uint8)).save(
        out / "back_diff.png")
    # page edges: off-white with the sheets as faint lines across the thickness (v)
    pw, ph = 512, 64
    pages = paper((pw, ph), (226, 220, 200), 84)
    lines = 1 - 0.12 * (np.sin(np.arange(ph) * 2.2 + rng.random(ph) * 2) > 0.6)
    pages *= lines[:, None, None]
    Image.fromarray((_srgb(pages) * 255).astype(np.uint8)).save(out / "pages_diff.png")
    for f in sorted(out.glob("*_diff.png")):
        print("  ", f)


ACG = pathlib.Path(__file__).resolve().parent / "blender" / "sources" / "ambientcg"


def _ambientcg(asset: str) -> pathlib.Path:
    """ambientCG's 2K scan [asset] (CC0), fetched into tools/blender/sources once."""
    import io
    import urllib.request
    import zipfile

    folder = ACG / asset
    if not folder.exists():
        url = f"https://ambientcg.com/get?file={asset}_2K-JPG.zip"
        req = urllib.request.Request(url, headers={"User-Agent": "asset-fetch"})
        with urllib.request.urlopen(req) as r:
            zipfile.ZipFile(io.BytesIO(r.read())).extractall(folder)
    return folder


def _scan(asset: str, kind: str) -> np.ndarray:
    """One map of a scan as floats 0..1, its plank seams patched out (rows copied from just
    above): the table is plywood."""
    img = Image.open(_ambientcg(asset) / f"{asset}_2K-JPG_{kind}.jpg")
    a = np.asarray(img.convert("RGB")).astype(np.float32) / 255
    for row in (89, 728, 867, 1113, 1752):
        a[row - 4:row + 5] = a[row - 13:row - 4]
    return a


def table(out: pathlib.Path) -> None:
    """The field table: its plywood top painted olive drab, from ambientCG's scans of painted wood
    (PaintedWood009A, paint whole; 009B, worn to the wood): the whole paint layer, its scratches,
    dirt and sheen are the scan's, only recoloured to olive drab; the worn scan shows along the
    edges and where elbows rest (the near edge, v = 0). Colour, roughness and normal maps. And
    the steel frame repainted the same olive drab."""
    out.mkdir(parents=True, exist_ok=True)
    w, h = 2048, 1536  # the top is 1 m x 0.75 m: the scan's own scale, its top 0.75 m
    maps = {k: [_scan(a, k)[:h, :w] for a in ("PaintedWood009A", "PaintedWood009B")]
            for k in ("Color", "Roughness", "NormalGL")}
    od = _linear(np.array((74, 78, 52)) / 255)

    def olive(color):  # the scan's paint in olive drab, keeping its light and dark
        lin = _linear(color)
        lum = lin @ np.array([0.2126, 0.7152, 0.0722])
        return od * (lum / np.median(lum))[..., None] ** 0.9, lin

    whole, _ = olive(maps["Color"][0])
    worn_paint, worn_lin = olive(maps["Color"][1])
    c = maps["Color"][1]
    bare = np.clip((0.55 - (c[..., 1] - (c[..., 0] + c[..., 2]) / 2) * 6), 0, 1)  # not green
    worn = worn_paint * (1 - bare[..., None]) + worn_lin * 0.85 * bare[..., None]
    rng = np.random.default_rng(1983)
    n = Image.fromarray((rng.random((h // 8, w // 8)) * 255).astype(np.uint8))
    blot = np.asarray(n.filter(ImageFilter.GaussianBlur(5)).resize((w, h), Image.BICUBIC))
    blot = (blot.astype(np.float32) / 255 - 0.5) * 2
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)) / 70.0
    elbows = np.exp(-((yy - (h - 1)) / 300.0) ** 2) * (np.exp(-((xx - w * 0.3) / 300) ** 2)
                                                       + np.exp(-((xx - w * 0.7) / 300) ** 2))
    near = np.clip(1.0 - edge, 0, 1) ** 1.5 + 0.8 * elbows
    m = np.clip((near + 0.35 * blot) * 1.6 - 0.25, 0, 1)[..., None]  # where the worn scan shows
    col = whole * (1 - m) + worn * m
    Image.fromarray((_srgb(col) * 255).astype(np.uint8)).save(out / "top_diff.png")
    rough = maps["Roughness"][0] * (1 - m) + maps["Roughness"][1] * m
    Image.fromarray((rough * 255).astype(np.uint8)).save(out / "top_rough.png")
    nor = (maps["NormalGL"][0] * 2 - 1) * (1 - m) + (maps["NormalGL"][1] * 2 - 1) * m
    nor /= np.linalg.norm(nor, axis=2, keepdims=True)
    Image.fromarray(((nor * 0.5 + 0.5) * 255).astype(np.uint8)).save(out / "top_nor.png")
    repaint(TEX / "blue_metal_plate" / "blue_metal_plate_diff_1k.jpg", (70, 76, 50),
            out / "frame_diff.png", contrast=0.8)
    for f in sorted(out.glob("*.png")):
        print("  ", f)


def documents(out: pathlib.Path) -> None:
    """Paper the clipboard and manual pages are printed on (ui/table/documents/paper.gdshader):
    off-white bond with fibres, its edges handled grey; alpha is how well the ribbon inked each
    spot (0.7..1). And the fibres as a normal map."""
    out.mkdir(parents=True, exist_ok=True)
    w = h = 1024
    rng = np.random.default_rng(1983)

    def noise(r, sx=1.0):
        n = Image.fromarray((rng.random((h, w)) * 255).astype(np.uint8))
        if sx != 1.0:
            n = n.resize((int(w / sx), h)).resize((w, h), Image.BICUBIC)
        b = np.asarray(n.filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255
        return (b - b.mean()) / (b.std() + 1e-6)

    base = paper((w, h), (238, 234, 222), 90)
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)).astype(np.float32)
    handled = np.clip(1 - edge / 60, 0, 1) ** 2 * (0.7 + 0.3 * np.clip(noise(20), -1, 1))
    smudge = np.clip(noise(70) - 1.2, 0, 1) * 0.5  # a few faint thumb marks
    tone = 1 - 0.1 * handled - 0.06 * smudge
    col = base * tone[..., None] * _linear(np.array((255, 252, 244)) / 255)
    ink = np.clip(0.85 + 0.1 * noise(2.5) + 0.05 * noise(0.8), 0.7, 1.0)
    rgba = np.dstack([_srgb(col) * 255, ink * 255]).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(out / "paper_diff.png")
    hgt = 0.6 * noise(1.0, 4.0) + 0.4 * noise(0.6)
    dx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * 0.25
    dy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * 0.25
    nor = np.dstack([-dx, dy, np.ones_like(dx)])
    nor /= np.linalg.norm(nor, axis=2, keepdims=True)
    Image.fromarray(((nor * 0.5 + 0.5) * 255).astype(np.uint8)).save(out / "paper_nor.png")
    for f in sorted(out.glob("*.png")):
        print("  ", f)


def field_kit(out: pathlib.Path) -> None:
    """The tent's field kit: the olive-drab steel of the wire reel and folding chair."""
    out.mkdir(parents=True, exist_ok=True)
    repaint(TEX / "blue_metal_plate" / "blue_metal_plate_diff_1k.jpg", (64, 70, 48),
            out / "steel_diff.png", contrast=0.9)
    for f in sorted(out.glob("*.png")):
        print("  ", f)


# Fold lines of the map sheet, in UV: three upright folds and one across (MapPaper.gdshader).
MAP_FOLDS_U = (0.25, 0.5, 0.75)
MAP_FOLDS_V = (0.5,)


def _blur(a: np.ndarray, sigma: float) -> np.ndarray:
    """Gaussian blur in floating point (wraps at the edges), so smooth gradients keep every
    level instead of the few an 8-bit blur leaves."""
    fy = np.fft.fftfreq(a.shape[0])[:, None]
    fx = np.fft.fftfreq(a.shape[1])[None, :]
    g = np.exp(-2 * np.pi ** 2 * sigma ** 2 * (fx ** 2 + fy ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def _field_use(xx, yy, n, noise, rng) -> np.ndarray:
    """Grime from weeks in the field, for map_wear.png's R: uneven toning, thumb and finger
    prints where the sheet is held, greasy smears, flecks of mud."""
    grime = np.clip(noise(220) * 0.12 + 0.16, 0, 1) + np.clip(noise(60) - 1.2, 0, 1) * 0.35
    for _ in range(22):  # prints, mostly where hands hold the sheet: near the edges
        t, inset = rng.uniform(0.04, 0.96), abs(rng.normal(0.0, 0.05)) + 0.01
        cx, cy = [(t, inset), (t, 1 - inset), (inset, t), (1 - inset, t)][rng.integers(4)]
        if rng.random() < 0.25:  # some anywhere, from reading it
            cx, cy = rng.uniform(0.1, 0.9, 2)
        rx = rng.uniform(0.006, 0.011)
        ry, a = rx * rng.uniform(1.2, 1.5), rng.uniform(0, np.pi)
        u = ((xx - cx) * np.cos(a) + (yy - cy) * np.sin(a)) / rx
        v = (-(xx - cx) * np.sin(a) + (yy - cy) * np.cos(a)) / ry
        d = np.hypot(u, v)
        inside = d < 1.3
        if not inside.any():
            continue
        loops = np.hypot(u * 1.0, v * 0.8)[inside] * rx * n / 2.4  # ridges about 2.4 px apart
        ridge = 0.5 + 0.5 * np.sin(2 * np.pi * loops + u[inside] * 1.5)
        mask = np.clip(1.0 - d[inside], 0, 1) ** 0.6
        grime[inside] += mask * (0.3 + 0.5 * ridge) * rng.uniform(0.6, 1.0)
    smear = Image.new("L", (n, n), 0)
    draw = ImageDraw.Draw(smear)
    for _ in range(6):  # greasy smears: a dirty hand dragged across the sheet
        x, y = rng.uniform(0, n, 2)
        a, ln = rng.uniform(0, np.pi), rng.uniform(0.04, 0.15) * n
        draw.line([(x, y), (x + np.cos(a) * ln, y + np.sin(a) * ln)],
                  fill=int(rng.uniform(70, 130)), width=int(rng.uniform(0.012, 0.03) * n))
    smear = np.asarray(smear.filter(ImageFilter.GaussianBlur(n * 0.008))).astype(np.float32) / 255
    grime += smear * np.clip(0.7 + 0.3 * noise(16), 0, 1)
    # flecks of mud, thickest along the near edge where boots and kit come by
    near = np.clip(1 - (1 - yy) / 0.25, 0, 1) * 0.7 + 0.3
    flecks = np.clip(noise(1) - 2.7, 0, 1) * np.clip(noise(40) + 0.5, 0, 1) * near
    return grime + flecks * 2.5


def _stains(xx, yy, noise, rng) -> np.ndarray:
    """More stains for map_wear.png's B: the mug set down again (a ring slid half off), drips,
    and the tide mark a dried puddle of rain leaves."""
    out = np.zeros_like(xx)
    for cx, cy, r, keep in [(0.16, 0.22, 0.043, 0.6), (0.62, 0.9, 0.04, 1.0)]:
        d = np.hypot(xx - cx, yy - cy) / r
        part = np.clip((np.arctan2(yy - cy, xx - cx) / np.pi + 1) / 2 - (1 - keep), 0, 1) > 0
        out += np.exp(-((d - 1.0) / 0.04) ** 2) * part * (0.5 + 0.4 * np.clip(noise(8), -1, 1))
    for _ in range(12):  # drips
        cx, cy, r = rng.uniform(0.05, 0.95), rng.uniform(0.05, 0.95), rng.uniform(0.002, 0.007)
        d = np.hypot(xx - cx, yy - cy) / r
        out += np.clip(1.2 - d, 0, 1) * 0.3 + np.exp(-((d - 1.0) / 0.12) ** 2) * 0.35
    pool = np.clip(1 - np.hypot(xx - 0.33, yy - 0.64) / 0.1, 0, 1)
    puddle = noise(120) * 0.6 + pool * 3.0 - 1.2
    out += np.exp(-(puddle / 0.15) ** 2) * 0.4 + np.clip(puddle * 4, 0, 1) * 0.08  # rim, inside
    return _blur(out, 1.5)


def map_paper(out: pathlib.Path) -> None:
    """The map sheet's wear (MapPaper.gdshader) and the acetate over it. map_wear.png: R grime
    from handling (edges, folds, smudges), G ink rubbed off (along the folds, worst where they
    cross, and the edges), B a coffee ring's stain. acetate.png: how rough the acetate is where
    (fine scratches and fingerprint smudges on the gloss). ink_grain.png: the press's uneven ink."""
    out.mkdir(parents=True, exist_ok=True)
    n = 2048
    rng = np.random.default_rng(1983)

    def noise(r, shape=(n, n)):  # broad noise made small and scaled up, so it stays smooth
        k = max(1, int(r // 4))
        small = _blur(rng.random((shape[0] // k, shape[1] // k)), r / k).astype(np.float32)
        b = np.asarray(Image.fromarray(small, "F").resize(shape[::-1], Image.BICUBIC))
        return (b - b.mean()) / (b.std() + 1e-6)

    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    edge = np.minimum(np.minimum(xx, 1 - xx), np.minimum(yy, 1 - yy))
    fold_u = np.min([np.abs(xx - f) for f in MAP_FOLDS_U], axis=0)
    fold_v = np.min([np.abs(yy - f) for f in MAP_FOLDS_V], axis=0)
    fold = np.minimum(fold_u, fold_v)
    crossing = np.exp(-(fold_u / 0.012) ** 2) * np.exp(-(fold_v / 0.012) ** 2)
    ragged = 0.6 + 0.4 * np.clip(noise(3), -1, 1)
    grime = (np.clip(1 - edge / 0.03, 0, 1) ** 2 * 0.8 + np.exp(-(fold / 0.004) ** 2) * 0.35
             + crossing * 0.6) * ragged + np.clip(noise(60) - 1.3, 0, 1) * 0.5
    rub = (np.exp(-(fold / 0.0025) ** 2) * 0.55 + crossing * 0.9
           + np.clip(1 - edge / 0.008, 0, 1) * 0.6) * np.clip(0.5 + 0.5 * noise(1.5), 0, 1)
    cx, cy, r = 0.83, 0.68, 0.045  # a mug set down once, on the open map
    d = np.hypot(xx - cx, yy - cy) / r
    ring = np.exp(-((d - 1.0) / 0.035) ** 2) * (0.6 + 0.4 * np.clip(noise(8), -1, 1)) \
        + (d < 1.0) * 0.12
    grime = grime + _field_use(xx, yy, n, noise, np.random.default_rng(1985))
    ring = ring + _stains(xx, yy, noise, np.random.default_rng(1986))
    rgba = np.dstack([np.clip(grime, 0, 1), np.clip(rub, 0, 1), np.clip(ring, 0, 1),
                      np.ones_like(grime)])
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(out / "map_wear.png")
    m = 1024
    rough = 0.06 + 0.05 * np.clip(noise(40, (m, m)), -1, 1) + np.clip(noise(12, (m, m)) - 1.2, 0, 1) * 0.35
    img = Image.fromarray((np.clip(rough, 0, 1) * 255).astype(np.uint8))
    d2 = ImageDraw.Draw(img)
    for _ in range(140):  # fine scratches from pencils and the eraser
        x, y = rng.uniform(0, m, 2)
        a, ln = rng.uniform(0, np.pi), rng.uniform(10, 120)
        d2.line([(x, y), (x + np.cos(a) * ln, y + np.sin(a) * ln)],
                fill=int(rng.uniform(70, 140)), width=1)
    img.save(out / "acetate.png")
    # ink_grain.png: how evenly the press laid ink down, tiling (map_ink.gdshaderinc): fine speckle
    # over a soft mottle, filtered in frequency space so it wraps
    g = 256
    grng = np.random.default_rng(1984)
    fy, fx = np.meshgrid(np.fft.fftfreq(g), np.fft.fftfreq(g), indexing="ij")
    f2 = fx ** 2 + fy ** 2

    def wrapped(sigma):
        b = np.real(np.fft.ifft2(np.fft.fft2(grng.random((g, g))) * np.exp(-f2 * (2 * np.pi * sigma) ** 2 / 2)))
        return (b - b.mean()) / (b.std() + 1e-6)

    grain = 0.5 + 0.18 * wrapped(0.7) + 0.22 * wrapped(6.0)
    Image.fromarray((np.clip(grain, 0, 1) * 255).astype(np.uint8)).save(out / "ink_grain.png")
    for f in sorted(out.glob("*.png")):
        print("  ", f)


if __name__ == "__main__":
    jobs = {
        "card_box": lambda: card_box(SRC / "assets" / "models" / "card_box" / "textures"),
        "clock": lambda: clock(SRC / "assets" / "models" / "clock" / "textures"),
        "clipboard": lambda: clipboard(SRC / "assets" / "models" / "clipboard" / "textures"),
        "stationery": lambda: stationery(SRC / "assets" / "models" / "stationery" / "textures"),
        "manual": lambda: manual(SRC / "assets" / "models" / "field_manual" / "textures"),
        "table": lambda: table(SRC / "assets" / "models" / "table" / "textures"),
        "documents": lambda: documents(SRC / "assets" / "textures" / "paper"),
        "field_kit": lambda: field_kit(SRC / "assets" / "models" / "field_kit" / "textures"),
        "map_paper": lambda: map_paper(SRC / "assets" / "textures" / "map_paper"),
    }
    for job in sys.argv[1:] or jobs:
        jobs[job]()
