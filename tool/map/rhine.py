"""Cuts the middle line of the Rhine at every bridge, so that its name never sits under one.

  python rhine.py <osm dir>     reads w.json (river ways) and q.json (street ways), writes rhine.json here
"""
import json, os, sys

src = sys.argv[1]
ways = {e["id"]: [(p["lon"], p["lat"]) for p in e["geometry"]]
        for e in json.load(open(f"{src}/w.json", encoding="utf8"))["elements"]}
# From east to west, then north, as the river flows through Basel.
chain = [197492693, 464810147, 1467859267, 1467859266, 464810149, 1549167550, 91320954]
river = []
for i in chain:
    pts = ways[i]
    river += pts if not river else pts[1:] if pts[0] == river[-1] else pts

data = json.load(open(f"{src}/q.json", encoding="utf8"))["elements"]
node = {e["id"]: (e["lon"], e["lat"]) for e in data if e["type"] == "node"}
bridges = []
for e in data:
    if e["type"] == "way" and e["tags"].get("bridge"):
        p = [node[n] for n in e["nodes"]]
        bridges += list(zip(p, p[1:]))


def cross(a, b, c, d):
    r, s = (b[0] - a[0], b[1] - a[1]), (d[0] - c[0], d[1] - c[1])
    k = r[0] * s[1] - r[1] * s[0]
    if not k:
        return None
    t = ((c[0] - a[0]) * s[1] - (c[1] - a[1]) * s[0]) / k
    u = ((c[0] - a[0]) * r[1] - (c[1] - a[1]) * r[0]) / k
    return t if 0 <= t <= 1 and 0 <= u <= 1 else None


parts, now = [], [river[0]]
for a, b in zip(river, river[1:]):
    for t in sorted(t for c, d in bridges if (t := cross(a, b, c, d)) is not None):
        p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
        parts.append(now + [p])
        now = [p]
    now.append(b)
parts.append(now)


def length(p):
    return sum((((b[0] - a[0]) * 75.2) ** 2 + ((b[1] - a[1]) * 111.2) ** 2) ** 0.5 for a, b in zip(p, p[1:]))


parts = [p for p in parts if length(p) > 0.25]
# The zoom from which each stretch carries the name, so that a view shows one or two and not five.
first = [12, 16, 13, 15, 16, 14, 12, 14, 12]
assert len(parts) == len(first), "the bridges have changed, look at the list again"
for p, z in zip(parts, first):
    print(f"{length(p):.2f} km from zoom {z}  {p[0]} -> {p[-1]}")
# Read left to right: the river flows west, the letters run east.
out = {"type": "FeatureCollection", "features": [
    {"type": "Feature", "properties": {"from": z},
     "geometry": {"type": "LineString", "coordinates": [[round(x, 6), round(y, 6)] for x, y in p]}}
    for p, z in zip(parts, first)]}
json.dump(out, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "rhine.json"), "w"), separators=(",", ":"))
