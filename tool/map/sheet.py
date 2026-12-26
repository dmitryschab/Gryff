"""Contact sheet of the finished map tiles, to look at: python sheet.py <tile dir> <out dir>

Draws both themes at zoom 13, 14.5 and 16 the way a phone shows them (390 x 600 logical pixels, 3x).
Also takes the PNG folder of render.mjs, for a look before encoding.
"""
import math, os, sys
from PIL import Image

src, out = sys.argv[1:3]
spots = {"centre": (47.5575, 7.5930), "kiatoria": (47.5703, 7.6010)}
W, H, R = 390, 600, 3


def view(theme, lat, lng, zoom):
    z = min(16, max(12, math.floor(zoom + 0.5)))
    scale = 2 ** (zoom - z)
    n = 2 ** z
    cx = (lng + 180) / 360 * n * 256
    cy = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n * 256
    w, h = W / scale, H / scale
    x0, y0 = cx - w / 2, cy - h / 2
    im = Image.new("RGB", (round(w * R), round(h * R)), "#ff00ff")
    for x in range(int(x0 // 256), int((x0 + w) // 256) + 1):
        for y in range(int(y0 // 256), int((y0 + h) // 256) + 1):
            for ext in ("webp", "png"):
                f = f"{src}/{theme}/{z}_{x}_{y}.{ext}"
                if os.path.exists(f):
                    im.paste(Image.open(f).convert("RGB"), (round((x * 256 - x0) * R), round((y * 256 - y0) * R)))
                    break
    return im.resize((W * 2, H * 2), Image.LANCZOS)


os.makedirs(out, exist_ok=True)
for name, (lat, lng) in spots.items():
    for theme in ("light", "dark"):
        sheet = Image.new("RGB", (3 * (W * 2 + 20), H * 2), "#888888")
        for i, zoom in enumerate((13, 14.5, 16)):
            sheet.paste(view(theme, lat, lng, zoom), (i * (W * 2 + 20), 0))
        sheet.save(f"{out}/sheet_{name}_{theme}.png")
