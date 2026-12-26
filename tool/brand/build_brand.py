"""Writes the Gryff logo files, app icons and splash screens.

Run from anywhere:  python tool/brand/build_brand.py
Needs Pillow and fontTools. The drawing itself is in mark.py.
After a change of the drawing, copy the printed path into
lib/ui/kit/gryff_mark.dart as well.
"""

import json
from pathlib import Path

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw

from mark import GRID, HEAD, HEAD_R, bounds, centroid, mark_path, polygons

ROOT = Path(__file__).resolve().parents[2]
RES = ROOT / "android/app/src/main/res"
XCASSETS = ROOT / "ios/Runner/Assets.xcassets"

COBALT, NIGHT = "#1B3CFF", "#0A0D14"
WHITE, BLACK, COBALT_BRIGHT = "#FFFFFF", "#000000", "#6C86FF"

PATH = mark_path()
SHAPE = polygons(PATH)
BOX = bounds(SHAPE)
BOX_CENTRE = ((BOX[0] + BOX[2]) / 2, (BOX[1] + BOX[3]) / 2)
MASS = centroid(SHAPE)
# Ear and beak are light, the plate is heavy: a fifth of the way towards the
# centre of the ink looks centred.
OPTICAL = tuple(b + (m - b) / 5 for b, m in zip(BOX_CENTRE, MASS))


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


# Pictures ---------------------------------------------------------------

def ink(size, scale, centre=OPTICAL, offset=(0.5, 0.5)):
    """Coverage of the mark on a square of `size` px, `scale` px per grid unit."""
    over = 8 if size <= 512 else 4
    img = Image.new("L", (size * over, size * over), 0)
    draw = ImageDraw.Draw(img)
    for poly in SHAPE:
        draw.polygon([(((x - centre[0]) * scale + offset[0] * size) * over,
                       ((y - centre[1]) * scale + offset[1] * size) * over)
                      for x, y in poly], fill=255)
    return img.resize((size, size), Image.Resampling.BOX)


def icon(size, background, colour, share):
    """An opaque square icon. `share` is the height of the mark in the icon."""
    img = Image.new("RGB", (size, size), background)
    img.paste(colour, (0, 0, size, size), ink(size, size * share / (BOX[3] - BOX[1])))
    return img


def save(img, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)


# Logo files -------------------------------------------------------------

def svgs():
    head = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {} {}"><title>Gryff</title>'
    write(ROOT / "assets/brand/gryff-mark.svg",
          head.format(GRID, GRID) + f'<path d="{PATH}"/></svg>\n')

    # The plate of the mark is as high as the capital G and stands on the same
    # line. The ear sticks out above, the y hangs below.
    font = TTFont(ROOT / "assets/fonts/ArchivoWide-900.ttf")
    glyphs, widths = font.getGlyphSet(), font["hmtx"]
    em = 2 * HEAD_R / (font["OS/2"].sCapHeight / 1000)
    base = HEAD[1] + HEAD_R
    x = BOX[2] + 0.09 * em
    pen = SVGPathPen(glyphs, ntos=lambda v: f"{v:.1f}".rstrip("0").rstrip("."))
    k = em / 1000
    for name in ("G", "r", "y", "f_f"):  # with the ligature, as Flutter sets it
        glyphs[name].draw(TransformPen(pen, (k, 0, 0, -k, x, base)))
        x += (widths[name][0] / 1000 - 0.015) * em
    width, height = round(x + 0.015 * em), round(base + 0.21 * em) + 1
    write(ROOT / "assets/brand/gryff-wordmark.svg",
          head.format(width, height) + f'<path d="{PATH}"/><path d="{pen.getCommands()}"/></svg>\n')


# Android ----------------------------------------------------------------

def vector(dp, mark_dp):
    """A white mark, `mark_dp` high, in the middle of a `dp` canvas."""
    k = mark_dp / (BOX[3] - BOX[1])
    return f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Made by tool/brand/build_brand.py -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="{dp}dp"
    android:height="{dp}dp"
    android:viewportWidth="{dp}"
    android:viewportHeight="{dp}">
    <group
        android:scaleX="{k:.4f}"
        android:scaleY="{k:.4f}"
        android:translateX="{dp / 2 - OPTICAL[0] * k:.3f}"
        android:translateY="{dp / 2 - OPTICAL[1] * k:.3f}">
        <path
            android:fillColor="#FFFFFFFF"
            android:pathData="{PATH}" />
    </group>
</vector>
"""


def android():
    note = '<?xml version="1.0" encoding="utf-8"?>\n<!-- Made by tool/brand/build_brand.py -->\n'
    write(RES / "values/colors.xml", note + f"""<resources>
    <color name="gryff_cobalt">{COBALT}</color>
</resources>
""")
    # Launchers cut a 72 dp shape out of the 108 dp canvas.
    write(RES / "drawable/ic_launcher_foreground.xml", vector(108, 47))
    write(RES / "mipmap-anydpi-v26/ic_launcher.xml", note + """<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/gryff_cobalt" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
""")
    # Android 7 shows these as they are: a rounded square with a little air.
    for folder, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        img = icon(size, COBALT, WHITE, 0.58).convert("RGBA")
        mask = Image.new("L", (size * 8, size * 8), 0)
        edge = size * 8 / 24
        ImageDraw.Draw(mask).rounded_rectangle(
            (edge, edge, size * 8 - edge - 1, size * 8 - edge - 1), size * 8 * 0.2, fill=255)
        img.putalpha(mask.resize((size, size), Image.Resampling.BOX))
        save(img, RES / f"mipmap-{folder}/ic_launcher.png")

    # Android 12 and later show 192 dp of a 288 dp canvas, as a circle.
    write(RES / "drawable/ic_splash.xml", vector(288, 120))
    # Before that the window background is the splash.
    write(RES / "drawable/launch_mark.xml", vector(160, 120))


# iOS --------------------------------------------------------------------

IOS_SIZES = [("20x20", 2), ("20x20", 3), ("29x29", 2), ("29x29", 3), ("38x38", 2), ("38x38", 3),
             ("40x40", 2), ("40x40", 3), ("60x60", 2), ("60x60", 3), ("64x64", 2), ("64x64", 3),
             ("68x68", 2), ("76x76", 2), ("83.5x83.5", 2), ("1024x1024", 1)]
IOS_LOOKS = {None: (COBALT, WHITE), "dark": (NIGHT, COBALT_BRIGHT), "tinted": (BLACK, WHITE)}


def ios():
    folder = XCASSETS / "AppIcon.appiconset"
    for old in folder.glob("Icon-App-*.png"):
        old.unlink()
    images = []
    for look, (background, colour) in IOS_LOOKS.items():
        for size, scale in IOS_SIZES:
            name = f"Icon-App-{look + '-' if look else ''}{size}@{scale}x.png"
            img = icon(round(float(size.split("x")[0]) * scale), background, colour, 0.62)
            save(img.convert("L") if look == "tinted" else img, folder / name)
            entry = {"filename": name, "idiom": "universal", "platform": "ios",
                     "scale": f"{scale}x", "size": size}
            if scale == 1:
                del entry["scale"]
            if look:
                entry["appearances"] = [{"appearance": "luminosity", "value": look}]
            images.append(entry)
    write(folder / "Contents.json",
          json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")

    for scale, name in ((1, "LaunchImage"), (2, "LaunchImage@2x"), (3, "LaunchImage@3x")):
        size = 160 * scale
        img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
        img.putalpha(ink(size, 120 * scale / (BOX[3] - BOX[1])))
        save(img, XCASSETS / f"LaunchImage.imageset/{name}.png")


if __name__ == "__main__":
    svgs()
    android()
    ios()
    print(PATH)
