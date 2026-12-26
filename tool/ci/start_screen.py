"""Does this picture show the start screen of the app? Usage: start_screen.py picture.bmp

Looks for the four colour fields from top to bottom, close to the left edge
where no text stands. Needs nothing but Python.
"""

import struct
import sys

FIELDS = [
    ("white top", 0.24, (255, 255, 255)),
    ("order food", 0.38, (255, 156, 138)),
    ("run a restaurant", 0.62, (255, 224, 138)),
    ("deliver", 0.88, (10, 13, 20)),
]


def pixel(data, x, y):
    start, = struct.unpack_from("<I", data, 10)
    width, height = struct.unpack_from("<ii", data, 18)
    size = struct.unpack_from("<H", data, 28)[0] // 8
    row = (width * size + 3) // 4 * 4
    line = int(y * abs(height))
    if height > 0:  # stored from bottom to top
        line = height - 1 - line
    at = start + line * row + int(x * width) * size
    blue, green, red = data[at], data[at + 1], data[at + 2]
    return red, green, blue


def main():
    with open(sys.argv[1], "rb") as file:
        data = file.read()
    wrong = 0
    for name, y, want in FIELDS:
        got = pixel(data, 0.02, y)
        ok = max(abs(a - b) for a, b in zip(got, want)) <= 28
        wrong += not ok
        print("ok   " if ok else "WRONG", name, "wanted", want, "got", got)
    sys.exit(1 if wrong else 0)


if __name__ == "__main__":
    main()
