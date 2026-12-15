"""Campaign map in the CRT look, drawn from vector data of Europe in 1984.

Natural Earth 10m (public domain): countries, merged to 1984 (Czechoslovakia, Yugoslavia,
USSR), lakes, the West German states. OpenHistoricalMap (CC0): the GDR, its 14 Bezirke and
East Berlin; West Berlin is the hole in the GDR. The picture covers the same Web Mercator
window as the old traced map (fit_<key>.json), so mission pins stay where they are. The menu
board's window is MENU_WINDOW; its projection must match TheatreBoard.SCALE / OFFSET (printed).

usage (from the repo root, after `python tools/map/fetch_data.py`):
  python tools/map/render_map.py nato src/assets/textures/campaigns/nato_autumn_fire_crt.png src/assets/fonts/ibm_plex_mono
  python tools/map/render_map.py ddr src/assets/textures/campaigns/ddr_berlin_gambit_crt.png src/assets/fonts/ibm_plex_mono
  python tools/map/render_map.py menu src/assets/textures/main_menu_map_crt.png src/assets/fonts/ibm_plex_mono
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage

from geo import HERE, apply, feature_polys, load_geojson, merc, ohm_relations

SIZE = {"nato": (1848, 1008), "ddr": (1920, 1080), "menu": (1872, 1032)}
# the main menu's board: its own window (lon centre, lat south, lat north), not fitted
MENU_WINDOW = (3.38, 41.1985, 57.7439)
SS = 3  # supersampling for smooth lines

BG = np.array([0.011, 0.014, 0.02]) * 255
LINE_DIM = np.array([0.15, 0.18, 0.23]) * 255
TEXT = np.array([0.8, 0.92, 1.0]) * 255
EAST = np.array([1.0, 0.16, 0.12]) * 255

# 1984 countries from today's
MERGE = {"CZE": "CSK", "SVK": "CSK", "SVN": "YUG", "HRV": "YUG", "BIH": "YUG", "SRB": "YUG",
         "MNE": "YUG", "MKD": "YUG", "KOS": "YUG", "RUS": "SUN", "BLR": "SUN", "UKR": "SUN",
         "LTU": "SUN", "LVA": "SUN", "EST": "SUN", "MDA": "SUN"}
WARSAW_PACT = {"DDR", "POL", "CSK", "HUN", "SUN", "ROU", "BGR"}
WEST_STATES = ["Schleswig-Holstein", "Hamburg", "Niedersachsen", "Bremen", "Nordrhein-Westfalen",
               "Hessen", "Rheinland-Pfalz", "Saarland", "Baden-Württemberg", "Bayern"]
# state / Bezirk label text (None: a city state, marked as a city instead)
STATE_NAMES = {
    "Schleswig-Holstein": "Schleswig|Holstein", "Hamburg": None, "Niedersachsen": "Lower Saxony",
    "Bremen": None, "Nordrhein-Westfalen": "North Rhine|Westphalia", "Hessen": "Hesse",
    "Rheinland-Pfalz": "Rhineland|Palatinate", "Saarland": "Saarland",
    "Baden-Württemberg": "Baden|Württemberg", "Bayern": "Bavaria", "West Berlin": None,
    "Bezirk Rostock": "Rostock", "Bezirk Schwerin": "Schwerin",
    "Bezirk Neubrandenburg": "Neubrandenburg", "Bezirk Potsdam": "Potsdam",
    "Bezirk Frankfurt (Oder)": "Frankfurt|(Oder)", "Bezirk Cottbus": "Cottbus",
    "Bezirk Magdeburg": "Magdeburg", "Bezirk Halle": "Halle", "Bezirk Leipzig": "Leipzig",
    "Bezirk Dresden": "Dresden", "Bezirk Karl-Marx-Stadt": "Karl-Marx-Stadt",
    "Bezirk Erfurt": "Erfurt", "Bezirk Gera": "Gera", "Bezirk Suhl": "Suhl", "Ostberlin": None,
}
# country labels (lon, lat); kept inside the picture
# country labels: country code, names to try (longest first, "|" breaks a line), preferred (lon, lat)
COUNTRIES = [("DNK", ["DENMARK"], 9.2, 56.0), ("SWE", ["SWEDEN"], 14.2, 56.6),
             ("GBR", ["GREAT|BRITAIN", "BRITAIN", "U.K."], 0.0, 52.4),
             ("NLD", ["NETHERLANDS", "NETHER-|LANDS"], 5.6, 52.3), ("BEL", ["BELGIUM"], 4.6, 50.7),
             ("FRA", ["FRANCE"], 3.2, 48.0), ("CHE", ["SWITZERLAND", "SWITZER-|LAND"], 8.0, 46.8),
             ("AUT", ["AUSTRIA"], 14.6, 47.5), ("ITA", ["ITALY"], 11.0, 45.7),
             ("YUG", ["YUGOSLAVIA"], 16.2, 45.5), ("HUN", ["HUNGARY"], 19.2, 47.2),
             ("CSK", ["CZECHOSLOVAKIA", "CZECHO-|SLOVAKIA"], 16.0, 49.6),
             ("POL", ["POLAND"], 19.4, 52.3), ("SUN", ["USSR"], 23.0, 54.8),
             ("LUX", ["LUX."], 6.1, 49.7), ("IRL", ["IRELAND"], -8.0, 53.2),
             ("ROU", ["ROMANIA"], 24.6, 46.0), ("NOR", ["NORWAY"], 8.5, 59.0),
             ("ESP", ["SPAIN"], -3.5, 41.6)]
CITIES = [("Hamburg", 10.00, 53.55), ("Bremen", 8.80, 53.08), ("Berlin", 13.40, 52.52)]

def project(p, ring):
    return apply(p, merc(ring)) * SS


def fill(canvas, polys, value, p):
    """Fill polygons (outer + holes) with value."""
    for poly in polys:
        rings = [np.round(project(p, r)).astype(np.int32) for r in poly]
        m = np.zeros(canvas.shape, np.uint8)
        cv2.fillPoly(m, rings[:1], 1)
        if len(rings) > 1:
            cv2.fillPoly(m, rings[1:], 0)
        canvas[m > 0] = value


def main():
    key, out, font_dir = sys.argv[1:4]
    w, h = SIZE[key]
    if key == "menu":
        lon_c, lat_s, lat_n = MENU_WINDOW
        ys = merc(np.array([[0.0, lat_s], [0.0, lat_n]]))[:, 1]
        sc = h / (ys[1] - ys[0])
        p = np.array([sc, sc, w / 2 - lon_c * sc, ys[1] * sc])
        print("menu projection (scale x, scale y, offset x, offset y):", p.round(4).tolist())
    else:
        p = np.array(json.load(open(os.path.join(HERE, f"fit_{key}.json"))))
    W, H = w * SS, h * SS
    # pad: the old picture's window, a little wider so edges don't cut through countries' rings
    countries = np.zeros((H, W), np.int16)  # 0 sea
    names = ["sea"]
    for f in load_geojson("ne_10m_admin_0_countries.geojson"):
        a3 = f["properties"]["ADM0_A3"]
        bbox = np.concatenate([r for poly in feature_polys(f["geometry"]) for r in poly])
        if bbox[:, 0].max() < -25 or bbox[:, 0].min() > 40 or bbox[:, 1].max() < 38 or bbox[:, 1].min() > 64:
            continue
        code = MERGE.get(a3, a3)
        if code not in names:
            names.append(code)
        fill(countries, feature_polys(f["geometry"]), names.index(code), p)
    # Germany 1984: the GDR is today's eastern states (same outline as the rest of the data)
    states = np.zeros((H, W), np.int16)  # 0 none
    snames = ["none"]
    names += ["DDR"]
    deu, ddr = names.index("DEU"), names.index("DDR")
    s1 = load_geojson("ne_10m_admin_1_states_provinces.geojson")
    for f in s1:
        pr = f["properties"]
        if pr["adm0_a3"] != "DEU":
            continue
        if pr["name"] in WEST_STATES:
            snames.append(pr["name"])
            fill(states, feature_polys(f["geometry"]), len(snames) - 1, p)
    east = (countries == deu) & (states == 0)
    countries[east] = ddr
    # Bezirke + East Berlin over the GDR, gaps take the nearest one
    bez = np.zeros((H, W), np.int16)
    rel = ohm_relations("bez_geom.json")
    for n, parts in rel.items():
        snames.append(n)
        fill(bez, [[r] for r in parts["outer"]], len(snames) - 1, p)
    _, (iy, ix) = ndimage.distance_transform_edt(bez == 0, return_indices=True)
    states[east] = bez[iy, ix][east]
    # West Berlin: the hole in the GDR
    gdr = ohm_relations("ddr_geom.json")["Deutsche Demokratische Republik"]
    snames.append("West Berlin")
    wb = np.zeros((H, W), np.int16)
    fill(wb, [[r] for r in gdr["inner"]], 1, p)
    wb = (wb > 0) & (countries == ddr)
    countries[wb] = deu
    states[wb] = len(snames) - 1
    # lakes (bigger ones) are water
    lakes = np.zeros((H, W), np.uint8)
    for f in load_geojson("ne_10m_lakes.geojson"):
        fill(lakes, feature_polys(f["geometry"]), 1, p)
    n_l, lab_l, st_l, _ = cv2.connectedComponentsWithStats(lakes, connectivity=8)
    big = st_l[:, cv2.CC_STAT_AREA] >= 150 * SS * SS
    big[0] = False
    water = big[lab_l]
    countries[water] = 0
    states[water] = 0

    # region edges, supersampled then averaged down: smooth even lines
    code = countries.astype(np.int32) * 1000 + states
    edge = np.zeros((H, W), bool)
    edge[:-1] |= code[:-1] != code[1:]
    edge[:, :-1] |= code[:, :-1] != code[:, 1:]
    edge[:SS * 2] = edge[-SS * 2:] = False
    edge[:, :SS * 2] = edge[:, -SS * 2:] = False
    edge = cv2.dilate(edge.astype(np.uint8), np.ones((3, 3), np.uint8))
    strength = np.clip(cv2.resize(edge.astype(np.float32), (w, h), interpolation=cv2.INTER_AREA) * 1.5, 0, 1)

    # per output pixel: fill level and side
    c_small = cv2.resize(countries, (w, h), interpolation=cv2.INTER_NEAREST)
    s_small = cv2.resize(states, (w, h), interpolation=cv2.INTER_NEAREST)
    is_east = np.isin(c_small, [names.index(c) for c in WARSAW_PACT if c in names])
    germany = np.isin(c_small, [deu, ddr])
    land = c_small > 0
    fill_lvl = np.where(germany, 1.0, np.where(land, 0.3, 0.0))
    east_f = is_east.astype(np.float32)
    # a line is red when every land it touches is eastern
    k = np.ones((5, 5), np.uint8)
    west_land = cv2.dilate((land & ~is_east).astype(np.uint8), k)
    line_east = cv2.GaussianBlur((cv2.dilate(is_east.astype(np.uint8), k) & (1 - west_land)).astype(np.float32), (0, 0), 1)
    near_de = cv2.GaussianBlur(cv2.dilate(germany.astype(np.uint8), k).astype(np.float32), (0, 0), 1)
    strength = strength * (0.45 + 0.55 * near_de)

    img = np.tile(BG, (h, w, 1))
    img += (LINE_DIM * 0.3)[None, None] * fill_lvl[..., None] * (1 - east_f[..., None])
    img += EAST[None, None] * ((0.05 + 0.05 * fill_lvl) * east_f)[..., None]
    if key != "menu":  # the menu's frame draws its own grid
        grid = np.zeros((h, w))
        grid[::96, :] = 1
        grid[:, ::96] = 1
        img += (LINE_DIM * 0.35)[None, None] * grid[..., None]
    glow = np.clip(cv2.GaussianBlur(strength, (0, 0), 4) * 1.6, 0, 1)
    line_col = TEXT[None, None] * (1 - line_east[..., None]) + (EAST * 0.65)[None, None] * line_east[..., None]
    img += line_col * (strength[..., None] * 0.85 + glow[..., None] * 0.35)
    img = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))

    img = labels(img, out, font_dir, p, w, h, s_small, snames, c_small, names, key != "menu")
    if key == "menu":  # fades out to the edges and dims behind the menu column on the left
        ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
        edge_d = np.minimum.reduce([xs, w - 1 - xs, ys, h - 1 - ys])
        t = np.clip(edge_d / 160.0, 0, 1)
        a = t * t * (3 - 2 * t)
        m = np.clip((xs - 480.0) / 260.0, 0, 1)
        a *= 0.4 + 0.6 * m * m * (3 - 2 * m)
        img = img.convert("RGBA")
        img.putalpha(Image.fromarray((a * 255).astype(np.uint8)))
    img.save(out)
    print("wrote", out, img.size)


def labels(pil, out, font_dir, p, w, h, s_small, snames, c_small, cnames, region_names=True):
    over = Image.new("RGBA", pil.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    reg = f"{font_dir}/IBMPlexMono-Regular.ttf"
    med = f"{font_dir}/IBMPlexMono-Medium.ttf"

    def at(lon, lat):
        return apply(p, merc(np.array([[lon, lat]], float)))[0]

    def block(lines, font):
        boxes = [d.textbbox((0, 0), t, font=font) for t in lines]
        lh = max(b[3] - b[1] for b in boxes) + 6
        return boxes, max(b[2] - b[0] for b in boxes), lh * len(lines), lh

    def draw(lines, cx, cy, font, col):
        boxes, _, total, lh = block(lines, font)
        y0 = cy - total / 2
        for i, (t, b) in enumerate(zip(lines, boxes)):
            d.text((cx - (b[2] - b[0]) / 2 - b[0], y0 + i * lh - b[1] + 3), t, font=font, fill=col)

    def place(mask, options, prefer, col):
        """Draw the first option (lines, font) whose whole box fits inside mask, as near prefer
        as it can be; nothing when none fits."""
        m = mask.astype(np.uint8)
        m[:8] = m[-8:] = 0
        m[:, :8] = m[:, -8:] = 0
        for lines, font in options:
            _, tw, th, _ = block(lines, font)
            k = np.ones((int(th) + 6, int(tw) + 10), np.uint8)
            if k.shape[0] >= h or k.shape[1] >= w:
                continue
            ok = cv2.erode(m, k, borderValue=0)
            ys, xs = np.nonzero(ok)
            if len(xs):
                i = np.argmin((xs - prefer[0]) ** 2 + (ys - prefer[1]) ** 2)
                draw(lines, xs[i], ys[i], font, col)
                taken[max(0, ys[i] - k.shape[0] // 2):ys[i] + k.shape[0] // 2,
                      max(0, xs[i] - k.shape[1] // 2):xs[i] + k.shape[1] // 2] = 0
                return True
        return False

    # labels keep clear of the city marks and their names, and of each other
    taken = np.ones((h, w), np.uint8)
    cities = CITIES if region_names else []  # the menu board draws its own
    for _, lon, lat in cities:
        x, y = at(lon, lat)
        cv2.rectangle(taken, (int(x - 20), int(y - 22)), (int(x + 95), int(y + 22)), 0, -1)
    c_col = tuple(int(c) for c in TEXT * 0.55) + (255,)
    for code, texts, lon, lat in COUNTRIES:
        if code not in cnames:
            continue
        options = []
        for text in texts:
            lines = text.split("|")
            for size in (19, 16, 14):
                options.append(([" ".join(t) for t in lines], ImageFont.truetype(med, size)))
            for size in (14, 12):
                options.append((lines, ImageFont.truetype(med, size)))
        place((c_small == cnames.index(code)) & (taken > 0), options, at(lon, lat), c_col)
    s_col = tuple(int(c) for c in TEXT * 0.8) + (255,)
    for i, n in enumerate(snames):
        text = STATE_NAMES.get(n)
        if not text or not region_names:
            continue
        m = (s_small == i).astype(np.uint8)
        if m.sum() < 200:
            continue
        dt = cv2.distanceTransform(m, cv2.DIST_L2, 5)
        y, x = np.unravel_index(np.argmax(dt), dt.shape)
        big = 15 if n in WEST_STATES else 13
        lines = text.upper().split("|")
        options = [(lines, ImageFont.truetype(reg, sz)) for sz in (big, big - 2, big - 4)]
        options += [([" ".join(lines)], ImageFont.truetype(reg, sz)) for sz in (big - 2, big - 4)]
        place((m > 0) & (taken > 0), options, (x, y), s_col)
    t_col = tuple(int(c) for c in TEXT) + (255,)
    t_font = ImageFont.truetype(med, 13)
    for name, lon, lat in cities:
        x, y = at(lon, lat)
        d.rectangle((x - 3, y - 3, x + 3, y + 3), fill=t_col)
        b = d.textbbox((0, 0), name.upper(), font=t_font)
        d.text((x + 9 - b[0], y - (b[3] - b[1]) / 2 - b[1]), name.upper(), font=t_font, fill=t_col)
    glow_txt = over.filter(ImageFilter.GaussianBlur(3))
    pil = pil.convert("RGBA")
    glow_txt.putalpha(glow_txt.getchannel("A").point(lambda v: int(v * 0.6)))
    pil.alpha_composite(glow_txt)
    pil.alpha_composite(over)
    return pil.convert("RGB")


if __name__ == "__main__":
    main()
