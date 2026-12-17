"""Draw the map symbols terrain brushes tile or place (src/assets/terrain_brushes/symbol_*.png),
after US Army 1:50,000 sheets: point symbols in black ink, area patterns in their feature's
colour on a clear ground.

    python tools/map_symbols.py

Each symbol is drawn 4x larger and scaled down, so its edges are smooth.
"""

import pathlib

from PIL import Image, ImageDraw

OUT = pathlib.Path(__file__).resolve().parent.parent / "src" / "assets" / "terrain_brushes"
INK = (26, 23, 23, 255)
BLUE = (34, 107, 191, 255)
GREEN = (60, 130, 70, 255)
PX = 64
S = 4  # supersampling


def canvas():
    img = Image.new("RGBA", (PX * S, PX * S), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def save(img, name):
    img.resize((PX, PX), Image.LANCZOS).save(OUT / f"symbol_{name}.png")
    print("  ", OUT / f"symbol_{name}.png")


def w(px):
    return int(px * S)


def main():
    c = PX * S / 2
    # church: a building with a cross on it
    img, d = canvas()
    d.rectangle([c - w(9), c - w(2), c + w(9), c + w(16)], fill=INK)
    d.rectangle([c - w(2), c - w(26), c + w(2), c - w(2)], fill=INK)
    d.rectangle([c - w(9), c - w(20), c + w(9), c - w(16)], fill=INK)
    save(img, "church")
    # tower: a ringed dot
    img, d = canvas()
    d.ellipse([c - w(20), c - w(20), c + w(20), c + w(20)], outline=INK, width=w(5))
    d.ellipse([c - w(6), c - w(6), c + w(6), c + w(6)], fill=INK)
    save(img, "tower")
    # quarry: crossed picks
    img, d = canvas()
    for sx in (-1, 1):
        d.line([(c - sx * w(22), c + w(22)), (c + sx * w(22), c - w(22))], fill=INK, width=w(5))
        d.line([(c + sx * w(22) - sx * w(12), c - w(28)), (c + sx * w(22) + sx * w(6), c - w(10))],
               fill=INK, width=w(5))
    save(img, "quarry")
    # spot height: a dot
    img, d = canvas()
    d.ellipse([c - w(14), c - w(14), c + w(14), c + w(14)], fill=INK)
    save(img, "spot_height")
    # benchmark: a cross
    img, d = canvas()
    for sx in (-1, 1):
        d.line([(c - w(20), c - sx * w(20)), (c + w(20), c + sx * w(20))], fill=INK, width=w(6))
    save(img, "benchmark")
    # orchard: a tree ring in the middle of each tile
    img, d = canvas()
    d.ellipse([c - w(9), c - w(9), c + w(9), c + w(9)], outline=GREEN, width=w(3))
    save(img, "orchard")
    # vineyard: a row of stakes across the tile
    img, d = canvas()
    for x in (-21, -7, 7, 21):
        d.ellipse([c + w(x) - w(3), c - w(3), c + w(x) + w(3), c + w(3)], fill=GREEN)
    save(img, "vineyard")
    # intermittent water: blue hatching (tiles join into continuous diagonals)
    img, d = canvas()
    for k in range(-2, 3):
        o = k * PX * S / 2
        d.line([(o, PX * S), (o + PX * S, 0)], fill=BLUE, width=w(3))
    save(img, "intermittent_water")
    # cemetery: a small cross
    img, d = canvas()
    d.rectangle([c - w(2), c - w(10), c + w(2), c + w(12)], fill=INK)
    d.rectangle([c - w(8), c - w(5), c + w(8), c - w(1)], fill=INK)
    save(img, "cemetery")
    # school: a building with a pennant on a staff
    img, d = canvas()
    d.rectangle([c - w(8), c - w(2), c + w(8), c + w(14)], fill=INK)
    d.rectangle([c - w(8), c - w(26), c - w(5), c - w(2)], fill=INK)
    d.polygon([(c - w(5), c - w(26)), (c + w(10), c - w(21)), (c - w(5), c - w(16))], fill=INK)
    save(img, "school")
    # hospital: a filled disc
    img, d = canvas()
    d.ellipse([c - w(18), c - w(18), c + w(18), c + w(18)], fill=INK)
    save(img, "hospital")
    # heliport: an H in a ring, blue
    img, d = canvas()
    d.ellipse([c - w(24), c - w(24), c + w(24), c + w(24)], outline=BLUE, width=w(4))
    for x in (-10, 10):
        d.rectangle([c + w(x) - w(2.5), c - w(13), c + w(x) + w(2.5), c + w(13)], fill=BLUE)
    d.rectangle([c - w(10), c - w(2.5), c + w(10), c + w(2.5)], fill=BLUE)
    save(img, "heliport")
    # substation: a small filled square
    img, d = canvas()
    d.rectangle([c - w(10), c - w(10), c + w(10), c + w(10)], fill=INK)
    save(img, "substation")
    # obstructions: a flared mast with a dot at its foot; a group is two
    for name, xs in (("obstruction", (0,)), ("obstruction_group", (-11, 11))):
        img, d = canvas()
        for x in xs:
            top = (c + w(x), c - w(26))
            d.polygon([top, (c + w(x) - w(12), c + w(18)), (c + w(x) - w(3), c + w(4)),
                       (c + w(x), c - w(8)), (c + w(x) + w(3), c + w(4)),
                       (c + w(x) + w(12), c + w(18))], fill=BLUE)
            d.ellipse([c + w(x) - w(3), c + w(10), c + w(x) + w(3), c + w(16)], fill=BLUE)
        save(img, name)


if __name__ == "__main__":
    main()
