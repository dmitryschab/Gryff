"""Builds assets/map/basel.bin: street graph for cars and bikes, addresses, car-free inner city.

  python streets.py <osm dir> <out file>

The reader is lib/core/geo/basel_geo.dart; the two must agree on the format:
  "GRYF", version byte, then only varints (LEB128; signed ones zigzag). Positions are millionths of a
  degree, each stored as the difference to the one before; the first node and the first address count
  from 47.528, 7.545.
    names      count, then utf-8 strings with their length; name 0 is empty
    kinds      count, then per kind: car km/h, bike km/h, flags
               (1 car forward, 2 car back, 4 bike forward, 8 bike back, 16 never start or end here)
    nodes      count, then lat, lng
    edges      count, then: first node (signed, to the first node of the edge before), last node (signed,
               to the first node), kind, name, number of points between, the points (from the first node)
    places     count, then per place: postcode name, town name
    streets    count, then per street: name, place, number of addresses, per address: number string, lat, lng
    zones      count, then per ring: number of points, points
"""
import collections, json, math, re, sys

src, out = sys.argv[1:3]
load = lambda n: json.load(open(f"{src}/{n}", encoding="utf8"))
BOX = dict(west=7.545, south=47.528, east=7.640, north=47.592)
AREA = dict(west=7.530, south=47.518, east=7.655, north=47.602)  # streets go on a little outside the box
KX, KY = 111320 * math.cos(math.radians(47.56)), 111195  # metres per degree
inside = lambda lng, lat, b: b["west"] <= lng <= b["east"] and b["south"] <= lat <= b["north"]
meters = lambda a, b: math.hypot((b[0] - a[0]) * KX, (b[1] - a[1]) * KY)

# ---- car-free inner city -------------------------------------------------------------------------
rings = [f["geometry"]["coordinates"][0] for f in load("zone.geojson")["features"]]


def in_ring(p, ring):
    hit = False
    for (x1, y1), (x2, y2) in zip(ring, ring[1:]):
        if (y1 > p[1]) != (y2 > p[1]) and p[0] < (x2 - x1) * (p[1] - y1) / (y2 - y1) + x1:
            hit = not hit
    return hit


def deep_in_zone(pts):
    """More than half of a street lies in the zone, not only along its border."""
    size = deep = 0
    for a, b in zip(pts, pts[1:]):
        n = meters(a, b)
        x, y = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        near = [(x + i / KX, y + j / KY) for i, j in ((8, 0), (-8, 0), (0, 8), (0, -8))]
        size += n
        deep += n if any(all(in_ring(p, r) for p in near) for r in rings) else 0
    return deep * 2 > size

# ---- rules ---------------------------------------------------------------------------------------
# No motorways: scooters may not use them, and a courier in the tunnel under the city looks lost.
CAR = {"trunk": 55, "trunk_link": 40, "primary": 38, "primary_link": 30,
       "secondary": 36, "secondary_link": 30, "tertiary": 32, "tertiary_link": 28, "unclassified": 27,
       "residential": 24, "living_street": 13, "service": 10, "pedestrian": 6, "track": 8}
BIKE = {"primary": 13, "primary_link": 13, "secondary": 15, "secondary_link": 15, "tertiary": 17,
        "tertiary_link": 17, "unclassified": 18, "residential": 18, "living_street": 17, "service": 12,
        "cycleway": 19, "track": 12, "path": 11, "pedestrian": 10, "footway": 9, "busway": 12, "trunk": 11}
CLOSED = {"no", "private", "agricultural", "forestry", "agricultural;forestry", "permit", "emergency", "psv",
          "foot", "official", "military"}
ENDS_ONLY = {"destination", "delivery", "customers", "destination;agricultural"}


def rule(tags, *keys):
    """The value of the most specific access tag that is set."""
    return next((tags[k] for k in keys if k in tags), None)


def car_speed(t):
    kind = t["highway"]
    v = rule(t, "motorcar", "motor_vehicle", "vehicle", "access")
    if kind not in CAR or v in CLOSED:
        return 0
    if kind in ("pedestrian", "track") and v is None:
        return 0
    if kind == "service" and t.get("service") in ("emergency_access", "drive-through"):
        return 0
    s = CAR[kind]
    # May be driven to reach something there, but not to pass through.
    return max(2, s // 6) if v in ENDS_ONLY else s


def bike_speed(t):
    kind = t["highway"]
    own = t.get("bicycle")
    v = own or rule(t, "vehicle", "access")
    if kind not in BIKE or v in CLOSED or kind == "trunk" and own not in ("yes", "designated"):
        return 0
    s = BIKE[kind]
    if kind == "footway" and own not in ("yes", "designated", "permissive", "destination"):
        return 0
    if own == "dismount" or kind == "pedestrian" and own is None:
        return 4  # push the bike
    if kind in ("primary", "secondary", "tertiary") and any(
            k.startswith("cycleway") and x in ("lane", "track", "opposite_lane") for k, x in t.items()):
        s += 3
    if own == "use_sidepath":
        s = 8
    if kind == "path" and own is None:
        s = 7
    return max(3, s // 4) if v in ENDS_ONLY and own is None else s


def directions(t):
    one = t.get("oneway")
    round_ = t.get("junction") in ("roundabout", "circular")
    fwd, back = one != "-1", one == "-1" or not (one in ("yes", "true", "1") or round_ and one != "no")
    bf, bb = fwd, back
    mine = t.get("oneway:bicycle")
    if mine == "no" or any(k.startswith("cycleway") and v.startswith("opposite") for k, v in t.items()):
        bf = bb = True
    elif mine == "yes":
        bf, bb = True, False
    return fwd, back, bf, bb


# ---- graph ---------------------------------------------------------------------------------------
els = load("q.json")["elements"]
node = {e["id"]: (e["lon"], e["lat"]) for e in els if e["type"] == "node"}
ways = []
for e in els:
    if e["type"] == "way":
        t = e["tags"]
        car, bike = car_speed(t), bike_speed(t)
        if car or bike:
            ways.append((e["nodes"], t, car, bike))

used = collections.Counter()
for ns, *_ in ways:
    used.update(ns)
    used[ns[0]] += 1
    used[ns[-1]] += 1


def thin(p, tol=0.7):
    """Douglas-Peucker in metres."""
    if len(p) < 3:
        return p
    (ax, ay), (bx, by) = p[0], p[-1]
    dx, dy = (bx - ax) * KX, (by - ay) * KY
    n = dx * dx + dy * dy
    worst, at = 0, 0
    for i in range(1, len(p) - 1):
        x, y = (p[i][0] - ax) * KX, (p[i][1] - ay) * KY
        u = max(0, min(1, (x * dx + y * dy) / n)) if n else 0
        d = math.hypot(x - u * dx, y - u * dy)
        if d > worst:
            worst, at = d, i
    return [p[0], p[-1]] if worst <= tol else thin(p[:at + 1], tol)[:-1] + thin(p[at:], tol)


edges = []  # [from, to, points, car, bike, flags, name]
for ns, t, car, bike in ways:
    f, b, bf, bb = directions(t)
    name = t.get("name", "")
    hidden = 16 if t["highway"].startswith("trunk") or t.get("tunnel") not in (None, "no", "building_passage") else 0
    start = 0
    for i in range(1, len(ns)):
        if used[ns[i]] < 2 and i < len(ns) - 1:
            continue
        part, start = ns[start:i + 1], i
        # A loop needs a node in the middle, or it would start and end in the same one.
        for ids in ([part[:len(part) // 2 + 1], part[len(part) // 2:]] if part[0] == part[-1] and len(part) > 2 else [part]):
            pts = [node[n] for n in ids]
            if len(ids) < 2 or not all(inside(*p, AREA) for p in pts):
                continue
            c = 0 if t["highway"].split("_")[0] not in ("motorway", "trunk", "primary", "secondary") and deep_in_zone(pts) else car
            flags = hidden | (c and (f * 1 | b * 2)) | (bike and (bf * 4 | bb * 8))
            edges.append([ids[0], ids[-1], thin(pts), c, bike, flags, name])


# A cycle path beside a street has no name of its own; people know it by the street.
cell = lambda p: (int(p[0] * KX // 40), int(p[1] * KY // 40))
beside = collections.defaultdict(list)
for e in edges:
    if e[6]:
        for a, b in zip(e[2], e[2][1:]):
            for i in range(int(meters(a, b) // 20) + 2):
                k = i / (int(meters(a, b) // 20) + 1)
                beside[cell((a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k))].append((a, b, e[6]))


def street_beside(a, b):
    mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
    cx, cy = cell((mx, my))
    ux, uy, n = (b[0] - a[0]) * KX, (b[1] - a[1]) * KY, meters(a, b)
    best = (16, "")
    for c, d, name in {x for i in (-1, 0, 1) for j in (-1, 0, 1) for x in beside.get((cx + i, cy + j), ())}:
        vx, vy, m = (d[0] - c[0]) * KX, (d[1] - c[1]) * KY, meters(c, d)
        if not m or not n or abs(ux * vx + uy * vy) < 0.94 * m * n:
            continue
        px, py = (mx - c[0]) * KX, (my - c[1]) * KY
        t = max(0, min(1, (px * vx + py * vy) / m / m))
        best = min(best, (math.hypot(px - t * vx, py - t * vy), name))
    return best[1]


for e in edges:
    if not e[6] and e[4]:
        votes = collections.Counter()
        for a, b in zip(e[2], e[2][1:]):
            votes[street_beside(a, b)] += meters(a, b)
        name, much = votes.most_common(1)[0]
        if much * 2 > sum(votes.values()):
            e[6] = name


def main_part(edges, fwd, back):
    """Nodes from which every other one can be reached and which can be reached from everywhere."""
    out_, in_ = collections.defaultdict(list), collections.defaultdict(list)
    for a, b, _, _, _, fl, _ in edges:
        if fl & fwd:
            out_[a].append(b); in_[b].append(a)
        if fl & back:
            out_[b].append(a); in_[a].append(b)

    def reach(s, g):
        seen, todo = {s}, [s]
        while todo:
            for m in g[todo.pop()]:
                if m not in seen:
                    seen.add(m); todo.append(m)
        return seen
    best, tried = set(), set()
    for s in list(out_):
        if s not in tried:
            part = reach(s, out_) & reach(s, in_)
            tried |= part
            if len(part) > len(best):
                best = part
            if len(best) > len(out_) / 2:
                break
    return best


for fwd, back, speed in ((1, 2, 3), (4, 8, 4)):
    keep = main_part(edges, fwd, back)
    lost = 0
    for e in edges:
        if e[5] & (fwd | back) and not (e[0] in keep and e[1] in keep):
            e[5] &= ~(fwd | back)
            lost += 1
        if not e[5] & (fwd | back):
            e[speed] = 0
    print("car" if fwd == 1 else "bike", len(keep), "nodes in one piece,", lost, "edges cut off")
edges = [e for e in edges if e[5] & 15]

# Nodes where nothing branches are only there because a way was split; join them.
at = collections.defaultdict(list)
for i, e in enumerate(edges):
    at[e[0]].append(i); at[e[1]].append(i)
turned = lambda f: f & 16 | (f & 1) << 1 | (f & 2) >> 1 | (f & 4) << 1 | (f & 8) >> 1
gone = set()
for n in list(at):
    around = at[n]
    if len(around) != 2 or around[0] == around[1]:
        continue
    i, j = around
    a, b = edges[i], edges[j]
    if a[1] != n:
        a = [a[1], a[0], a[2][::-1], a[3], a[4], turned(a[5]), a[6]]
    if b[0] != n:
        b = [b[1], b[0], b[2][::-1], b[3], b[4], turned(b[5]), b[6]]
    if a[3:] != b[3:] or a[0] == b[1]:
        continue
    edges[i] = [a[0], b[1], a[2] + b[2][1:], *a[3:]]
    gone.add(j)
    at[b[1]] = [i if k == j else k for k in at[b[1]]]
edges = [e for i, e in enumerate(edges) if i not in gone]
for fwd, back in ((1, 2), (4, 8)):
    mine = {n for e in edges if e[5] & (fwd | back) for n in e[:2]}
    assert main_part(edges, fwd, back) == mine, "a street leads nowhere"

# ---- addresses -----------------------------------------------------------------------------------
els = load("a.json")["elements"]
seen = collections.Counter(e["tags"].get("addr:postcode") for e in els)
towns = collections.defaultdict(collections.Counter)
found = collections.defaultdict(list)
for e in els:
    t, p = e["tags"], e.get("center", e)
    street = (t.get("addr:street") or t.get("addr:place") or "").strip()
    number = re.sub(r"\s+", "", t["addr:housenumber"].replace(",", ";")).lower()
    code = t.get("addr:postcode")
    if seen[code] < 5:  # slips of the pen, a neighbour knows better
        code = None
    if code and t.get("addr:city"):
        towns[code][t["addr:city"]] += 1
    if not street or len(number) > 14 or not inside(p["lon"], p["lat"], BOX):
        continue
    # A door or house says more about the place than a shop that names its address.
    good = "entrance" in t or not any(k in t for k in ("amenity", "shop", "office", "tourism", "craft", "leisure"))
    for one in number.split(";"):
        if one:
            found[street, one].append(((p["lon"], p["lat"]), code, good))
by_street = collections.defaultdict(list)
for (street, number), hits in found.items():
    by_street[street] += [(p, code) for p, code, _ in hits if code]
streets = collections.defaultdict(dict)
for (street, number), hits in found.items():
    hits.sort(key=lambda h: (not h[2], -seen[h[1]] if h[1] else 0))
    taken = []
    for p, code, good in hits:
        if any(meters(p, q) < 200 for q in taken):
            continue
        taken.append(p)
        # Of the codes given for this very house, the common one; offices also use postbox codes.
        code = max((c for q, c, _ in hits if c and meters(p, q) < 200), key=seen.get, default=None)
        if not code:
            near, code = min(((meters(p, q), c) for q, c in by_street[street]), default=(9999, None))
            code = code if near < 600 else None
        if code:
            streets[street, code].setdefault(number, p)
streets = {k: v for k, v in streets.items() if v}
codes = sorted({c for _, c in streets}, key=lambda c: (len(c), c))
town = {c: towns[c].most_common(1)[0][0] if towns[c] else "" for c in codes}
print("addresses", sum(map(len, streets.values())), "in", len(streets), "streets;", town)

# ---- write ---------------------------------------------------------------------------------------
buf = bytearray(b"GRYF\x01")


def num(v):
    while v > 127:
        buf.append(v & 127 | 128)
        v >>= 7
    buf.append(v)


signed = lambda v: num(v * 2 if v >= 0 else -v * 2 - 1)


def string(s):
    b = s.encode()
    num(len(b))
    buf.extend(b)


fix = lambda p: (round(p[1] * 1e6), round(p[0] * 1e6))
last = (47_528_000, 7_545_000)


def point(p, base=None):
    global last
    a, b = fix(p), fix(base) if base else last
    signed(a[0] - b[0])
    signed(a[1] - b[1])
    last = a


def size(label, since=[len(buf)]):
    print(f"  {label:10}{(len(buf) - since[0]) / 1000:8.1f} kB")
    since[0] = len(buf)


names = [""] + sorted({e[6] for e in edges} | {s for s, _ in streets} | set(codes) | set(town.values()) - {""})
names = list(dict.fromkeys(names))
name_id = {n: i for i, n in enumerate(names)}
num(len(names))
for n in names:
    string(n)
size("names")

kinds = [k for k, _ in collections.Counter(tuple(e[3:6]) for e in edges).most_common()]
num(len(kinds))
for k in kinds:
    for v in k:
        num(v)

# Neighbours get neighbouring numbers: walk the city in narrow bands.
ids = {n for e in edges for n in e[:2]}
band = lambda n: int((node[n][1] - AREA["south"]) / 0.002)
order = sorted(ids, key=lambda n: (band(n), node[n][0] * (1 if band(n) % 2 else -1)))
node_id = {n: i for i, n in enumerate(order)}
num(len(order))
for n in order:
    point(node[n])
size("nodes")

edges.sort(key=lambda e: node_id[e[0]])
num(len(edges))
prev = 0
for a, b, pts, car, bike, flags, name in edges:
    signed(node_id[a] - prev)
    prev = node_id[a]
    signed(node_id[b] - prev)
    num(kinds.index((car, bike, flags)))
    num(name_id[name])
    num(len(pts) - 2)
    base = pts[0]
    for p in pts[1:-1]:
        point(p, base)
        base = p
size("edges")

num(len(codes))
for c in codes:
    num(name_id[c])
    num(name_id[town[c]])
natural = lambda s: (int(re.match(r"\d*", s)[0] or 0), s)
last = (47_528_000, 7_545_000)
num(len(streets))
for (street, code), numbers in sorted(streets.items()):
    num(name_id[street])
    num(codes.index(code))
    num(len(numbers))
    for n in sorted(numbers, key=natural):
        string(n)
        point(numbers[n])
size("addresses")

num(len(rings))
for r in rings:
    r = thin(r[: len(r) // 2 + 1], 1) + thin(r[len(r) // 2:], 1)[1:]
    num(len(r))
    for p in r:
        point(p)
size("zones")
open(out, "wb").write(buf)
print(f"{len(order)} nodes, {len(edges)} edges, {len(kinds)} kinds, {len(buf) / 1e6:.2f} MB")
