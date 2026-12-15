"""Download the map data render_map.py draws from into tools/map/data/ (not in git, ~65 MB).

Natural Earth 10m vectors (public domain) and OpenHistoricalMap relations (CC0): the GDR
(its inner ring is West Berlin) and its 14 Bezirke plus East Berlin, with geometry.
"""
import os
import urllib.parse
import urllib.request

from geo import DATA

NE = "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/"
NE_FILES = ["ne_10m_admin_0_countries.geojson", "ne_10m_admin_1_states_provinces.geojson",
            "ne_10m_lakes.geojson"]
OVERPASS = "https://overpass-api.openhistoricalmap.org/api/interpreter"
OHM = {
    "ddr_geom.json": [2692241],
    "bez_geom.json": [2695374, 2848745, 2692303, 2695373, 2692304, 2695375, 2695371, 2695372,
                      2695376, 2695367, 2695366, 2695369, 2695368, 2848744, 2693415],
}


def fetch(url, out, data=None):
    if os.path.exists(out):
        print("have", out)
        return
    print("fetching", url)
    req = urllib.request.Request(url, data=data, headers={"User-Agent": "map-render-script"})
    with urllib.request.urlopen(req, timeout=600) as r, open(out + ".part", "wb") as f:
        f.write(r.read())
    os.replace(out + ".part", out)


def main():
    os.makedirs(DATA, exist_ok=True)
    for name in NE_FILES:
        fetch(NE + name, os.path.join(DATA, name))
    for name, ids in OHM.items():
        query = "[out:json];relation(id:%s);out geom;" % ",".join(map(str, ids))
        body = urllib.parse.urlencode({"data": query}).encode()
        fetch(OVERPASS, os.path.join(DATA, name), body)


if __name__ == "__main__":
    main()
