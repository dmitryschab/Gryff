"""The geometry of the Gryff mark: circles, one ear, one beak, one eye.

All numbers live on a 240 x 240 grid. Angles are in degrees, 0 is right and
90 is down. The path uses only M, L, H, V, A and Z with absolute coordinates.
"""

import re
from math import acos, atan2, cos, degrees, hypot, pi, radians, sin, sqrt

GRID = 240

HEAD = (104, 139)  # the plate: outer circle of the G
HEAD_R = 88
COUNTER = (104, 132)  # inner circle of the G
COUNTER_R = 44
EAR_TIP = (40, 14)
EAR_BACK, EAR_FRONT = 209, 257  # where the ear leaves the plate
BROW = -30  # end of the upper stroke
BAR_LEFT, BAR_TOP, BAR_END = 104, 151, 178  # cross bar
BEAK_TIP = (218, 224)
BEAK_OVER = (46, 54)  # radii of the upper edge of the beak
BEAK_UNDER = 52  # radius of the lower edge
JAW = 36  # where the beak meets the plate again
EYE, EYE_R = (138, 121), 16


def _n(v):
    s = f"{v:.2f}".rstrip("0").rstrip(".")
    return "0" if s == "-0" else s


def _p(p):
    return f"{_n(p[0])} {_n(p[1])}"


def _on(c, r, deg):
    return c[0] + r * cos(radians(deg)), c[1] + r * sin(radians(deg))


def _touch(p, c, r):
    """Where a line from `p` touches the upper side of a circle."""
    dx, dy = p[0] - c[0], p[1] - c[1]
    return _on(c, r, degrees(atan2(dy, dx) - acos(r / hypot(dx, dy))))


def mark_path():
    """The plate with ear and beak, then the eye."""
    brow = _on(HEAD, HEAD_R, BROW)
    ear_back, ear_front = _on(HEAD, HEAD_R, EAR_BACK), _on(HEAD, HEAD_R, EAR_FRONT)
    foot = COUNTER[1] + sqrt(COUNTER_R**2 - (BAR_LEFT - COUNTER[0]) ** 2)
    x, y = EYE
    return "".join([
        f"M{_p(ear_back)}L{_p(EAR_TIP)}L{_p(ear_front)}",
        f"A{HEAD_R} {HEAD_R} 0 0 1 {_p(brow)}",
        f"L{_p(_touch(brow, COUNTER, COUNTER_R))}",
        f"A{COUNTER_R} {COUNTER_R} 0 1 0 {_p((BAR_LEFT, foot))}",
        f"V{BAR_TOP}H{BAR_END}",
        f"A{BEAK_OVER[0]} {BEAK_OVER[1]} 0 0 1 {_p(BEAK_TIP)}",
        f"A{BEAK_UNDER} {BEAK_UNDER} 0 0 0 {_p(_on(HEAD, HEAD_R, JAW))}",
        f"A{HEAD_R} {HEAD_R} 0 0 1 {_p(ear_back)}Z",
        f"M{x - EYE_R} {y}A{EYE_R} {EYE_R} 0 1 1 {x + EYE_R} {y}",
        f"A{EYE_R} {EYE_R} 0 1 1 {x - EYE_R} {y}Z",
    ])


def _arc(p0, rx, ry, large, sweep, p1):
    """Points along an SVG arc without rotation (SVG 1.1, appendix F.6.5)."""
    mx, my = (p0[0] - p1[0]) / 2, (p0[1] - p1[1]) / 2
    grow = sqrt((mx / rx) ** 2 + (my / ry) ** 2)
    if grow > 1:
        rx, ry = rx * grow, ry * grow
    top = rx**2 * ry**2 - rx**2 * my**2 - ry**2 * mx**2
    k = sqrt(max(0, top / (rx**2 * my**2 + ry**2 * mx**2)))
    k = -k if large == sweep else k
    cx, cy = k * rx * my / ry, -k * ry * mx / rx
    a0 = atan2((my - cy) / ry, (mx - cx) / rx)
    a1 = atan2((-my - cy) / ry, (-mx - cx) / rx)
    turn = a1 - a0
    if sweep and turn < 0:
        turn += 2 * pi
    if not sweep and turn > 0:
        turn -= 2 * pi
    cx, cy = cx + (p0[0] + p1[0]) / 2, cy + (p0[1] + p1[1]) / 2
    steps = max(8, int(abs(degrees(turn)) * 2))
    return [(cx + rx * cos(a0 + turn * i / steps), cy + ry * sin(a0 + turn * i / steps))
            for i in range(1, steps + 1)]


def polygons(path):
    """The path as lists of points, for drawing and measuring."""
    out, pts = [], []
    for cmd, args in re.findall(r"([MLHVAZ])([^MLHVAZ]*)", path):
        v = [float(a) for a in args.split()]
        if cmd == "M":
            pts = [tuple(v)]
        elif cmd == "L":
            pts.append(tuple(v))
        elif cmd == "H":
            pts.append((v[0], pts[-1][1]))
        elif cmd == "V":
            pts.append((pts[-1][0], v[0]))
        elif cmd == "A":
            pts += _arc(pts[-1], v[0], v[1], int(v[3]), int(v[4]), (v[5], v[6]))
        else:
            out.append(pts)
    return out


def bounds(polys):
    xs = [x for p in polys for x, _ in p]
    ys = [y for p in polys for _, y in p]
    return min(xs), min(ys), max(xs), max(ys)


def centroid(polys):
    """Centre of the inked area."""
    area = sx = sy = 0
    for p in polys:
        a = x = y = 0
        for (x0, y0), (x1, y1) in zip(p, p[1:] + p[:1]):
            c = x0 * y1 - x1 * y0
            a, x, y = a + c, x + (x0 + x1) * c, y + (y0 + y1) * c
        sign = 1 if a > 0 else -1
        area, sx, sy = area + sign * a / 2, sx + sign * x / 6, sy + sign * y / 6
    return sx / area, sy / area


def reach(polys, centre):
    """Radius of the smallest circle around `centre` that holds the mark."""
    return max(hypot(x - centre[0], y - centre[1]) for p in polys for x, y in p)


if __name__ == "__main__":
    shape = polygons(mark_path())
    print(mark_path())
    print("bounds", bounds(shape))
    print("centroid", centroid(shape))
    for c in ((120, 120), centroid(shape)):
        print("reach", c, reach(shape, c))
