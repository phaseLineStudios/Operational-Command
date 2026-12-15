"""Loading the map data: Natural Earth GeoJSON and OpenHistoricalMap relations (Overpass `out geom`)."""
import json
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
## downloaded by fetch_data.py; not in git
DATA = os.path.join(HERE, "data")


def load_geojson(name):
    with open(os.path.join(DATA, name), encoding="utf-8") as f:
        return json.load(f)["features"]


def merc(lonlat):
    """Web Mercator degrees of an Nx2 (lon, lat) array."""
    lon, lat = np.radians(lonlat[:, 0]), np.radians(lonlat[:, 1])
    return np.stack([np.degrees(lon), np.degrees(np.log(np.tan(np.pi / 4 + lat / 2)))], axis=1)


def apply(p, xy):
    """p = (scale x, scale y, offset x, offset y) on Mercator degrees; y flipped."""
    return np.stack([xy[:, 0] * p[0] + p[2], -xy[:, 1] * p[1] + p[3]], axis=1)


def feature_polys(geom):
    """[[outer, hole, ...], ...] as Nx2 (lon, lat) arrays."""
    if geom["type"] == "Polygon":
        return [[np.array(r, float) for r in geom["coordinates"]]]
    if geom["type"] == "MultiPolygon":
        return [[np.array(r, float) for r in p] for p in geom["coordinates"]]
    return []


def _key(pt):
    return (round(pt[0], 7), round(pt[1], 7))


def assemble_rings(ways):
    """Join way geometries (lists of (lon, lat)) end to end into closed rings."""
    ways = [list(w) for w in ways if len(w) >= 2]
    rings = []
    while ways:
        ring = ways.pop()
        while _key(ring[0]) != _key(ring[-1]):
            end = _key(ring[-1])
            for i, w in enumerate(ways):
                if _key(w[0]) == end:
                    ring += w[1:]
                    break
                if _key(w[-1]) == end:
                    ring += w[-2::-1]
                    break
            else:
                break  # open: data gap, dropped below
            ways.pop(i)
        if _key(ring[0]) == _key(ring[-1]) and len(ring) >= 4:
            rings.append(np.array(ring, float))
    return rings


def ohm_relations(name):
    """{name: {"outer": [rings], "inner": [rings]}} from an Overpass `out geom` file."""
    with open(os.path.join(DATA, name), encoding="utf-8") as f:
        els = json.load(f)["elements"]
    out = {}
    for e in els:
        parts = {"outer": [], "inner": []}
        for role in parts:
            ways = [[(p["lon"], p["lat"]) for p in m["geometry"]]
                    for m in e["members"] if m["type"] == "way" and m["role"] == role and "geometry" in m]
            parts[role] = assemble_rings(ways)
        out[e["tags"]["name"]] = parts
    return out


if __name__ == "__main__":
    for fn in ("bez_geom.json", "ddr_geom.json"):
        for n, p in ohm_relations(fn).items():
            areas = sorted((abs(np.sum(r[:-1, 0] * r[1:, 1] - r[1:, 0] * r[:-1, 1])) / 2 for r in p["inner"]), reverse=True)[:3]
            print(n, len(p["outer"]), "outer", len(p["inner"]), "inner", [round(a, 4) for a in areas])
