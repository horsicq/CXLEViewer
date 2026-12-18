#!/usr/bin/env python3
"""Regenerate the CXLEViewer icons from one vector description.

Only the Python standard library is used: shapes are rasterized with an
anti-aliased scanline renderer and written as PNG, ICO, ICNS and SVG.

    python packaging/generate_icons.py
"""
import math
import struct
import zlib
from array import array
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "icons"
NAME = "cxleviewer"
SIZES = (16, 24, 32, 48, 64, 128, 256, 512, 1024)
ICO_SIZES = (16, 24, 32, 48, 64, 128, 256)
ICO_PNG_FROM = 128  # larger ICO entries are PNG, smaller ones 32-bpp DIBs
ICNS_TYPES = ((16, b"icp4"), (32, b"icp5"), (64, b"icp6"), (128, b"ic07"),
              (256, b"ic08"), (512, b"ic09"), (1024, b"ic10"))

# ---- Design: document with a distinct color and project letter ---------
BACKGROUND = "#217E99"
GLYPH = ['10000', '10000', '10000', '10000', '10000', '10000', '11111']


def shapes():
    items = [("rrect", (40, 40, 984, 984, 200), BACKGROUND),
             ("rrect", (184, 124, 840, 900, 48), "#FFFFFF"),
             ("rrect", (254, 185, 770, 233, 16), BACKGROUND)]
    for row, cells in enumerate(GLYPH):
        for column, cell in enumerate(cells):
            if cell == "1":
                x, y = 287 + column * 90, 280 + row * 75
                items.append(("rect", (x, y, x + 90, y + 75), BACKGROUND))
    return items


def parse_color(text):
    text = text.lstrip("#")
    alpha = int(text[6:8], 16) if len(text) == 8 else 255
    return (int(text[0:2], 16), int(text[2:4], 16), int(text[4:6], 16), alpha)


# ---- Spans: the covered x-intervals of a shape on one horizontal line -----


def spans_rrect(geometry, y):
    x0, y0, x1, y1, r = geometry
    if y < y0 or y >= y1:
        return []
    dy = 0.0
    if y < y0 + r:
        dy = y0 + r - y
    elif y > y1 - r:
        dy = y - (y1 - r)
    inset = r - math.sqrt(max(0.0, r * r - dy * dy)) if dy else 0.0
    return [(x0 + inset, x1 - inset)]


def spans_circle(geometry, y):
    cx, cy, r = geometry
    dy = y - cy
    if abs(dy) >= r:
        return []
    half = math.sqrt(r * r - dy * dy)
    return [(cx - half, cx + half)]


def spans_ring(geometry, y):
    cx, cy, outer, inner = geometry
    spans = spans_circle((cx, cy, outer), y)
    if not spans:
        return []
    hole = spans_circle((cx, cy, inner), y)
    if not hole:
        return spans
    return [(spans[0][0], hole[0][0]), (hole[0][1], spans[0][1])]


def spans_polygon(points, y):
    crossings = []
    count = len(points)
    for index in range(count):
        (ax, ay), (bx, by) = points[index], points[(index + 1) % count]
        if (ay <= y < by) or (by <= y < ay):
            crossings.append(ax + (y - ay) * (bx - ax) / (by - ay))
    crossings.sort()
    return [(crossings[i], crossings[i + 1])
            for i in range(0, len(crossings) - 1, 2)]


def spans_of(kind, geometry, y):
    if kind == "rect":
        x0, y0, x1, y1 = geometry
        return [(x0, x1)] if y0 <= y < y1 else []
    if kind == "rrect":
        return spans_rrect(geometry, y)
    if kind == "circle":
        return spans_circle(geometry, y)
    if kind == "ring":
        return spans_ring(geometry, y)
    return spans_polygon(geometry, y)


# ---- Rasterizer ---------------------------------------------------------------


def render(size):
    """Returns top-down RGBA8 bytes of the icon at size x size."""
    scale = size / 1024.0
    samples = max(4, min(16, 4096 // size))  # vertical subsamples per pixel
    red = array("f", [0.0]) * (size * size)
    green = array("f", [0.0]) * (size * size)
    blue = array("f", [0.0]) * (size * size)
    alpha = array("f", [0.0]) * (size * size)
    coverage = array("f", [0.0]) * size
    for kind, geometry, color in shapes():
        cr, cg, cb, ca = parse_color(color)
        opacity = ca / 255.0
        for row in range(size):
            for index in range(size):
                coverage[index] = 0.0
            touched = False
            for sub in range(samples):
                y = (row + (sub + 0.5) / samples) / scale
                for left, right in spans_of(kind, geometry, y):
                    # Exact horizontal coverage, accumulated per pixel.
                    left *= scale
                    right *= scale
                    if right <= 0 or left >= size or right <= left:
                        continue
                    left = max(0.0, left)
                    right = min(float(size), right)
                    first, last = int(left), min(size - 1, int(right))
                    touched = True
                    if first == last:
                        coverage[first] += (right - left) / samples
                        continue
                    coverage[first] += (first + 1 - left) / samples
                    for index in range(first + 1, last):
                        coverage[index] += 1.0 / samples
                    if last < size:
                        coverage[last] += (right - last) / samples
            if not touched:
                continue
            base = row * size
            for index in range(size):
                c = coverage[index]
                if c <= 0.0:
                    continue
                a = min(1.0, c) * opacity
                at = base + index
                keep = 1.0 - a
                red[at] = cr * a + red[at] * keep
                green[at] = cg * a + green[at] * keep
                blue[at] = cb * a + blue[at] * keep
                alpha[at] = a + alpha[at] * keep
    pixels = bytearray(size * size * 4)
    for at in range(size * size):
        a = alpha[at]
        if a <= 0.0:
            continue
        # Channels are premultiplied while compositing; store straight RGBA.
        pixels[at * 4] = min(255, int(red[at] / a + 0.5))
        pixels[at * 4 + 1] = min(255, int(green[at] / a + 0.5))
        pixels[at * 4 + 2] = min(255, int(blue[at] / a + 0.5))
        pixels[at * 4 + 3] = min(255, int(a * 255 + 0.5))
    return bytes(pixels)


# ---- Encoders -----------------------------------------------------------------


def png(size, rgba):
    def chunk(kind, data):
        return (struct.pack(">I", len(data)) + kind + data +
                struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF))

    stride = size * 4
    raw = b"".join(b"\x00" + rgba[y * stride:(y + 1) * stride]
                   for y in range(size))
    return (b"\x89PNG\r\n\x1a\n" +
            chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)) +
            chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def dib(size, rgba):
    """32-bpp icon DIB: bottom-up BGRA plus an AND mask."""
    header = struct.pack("<IiiHHIIiiII", 40, size, size * 2, 1, 32, 0, 0, 0,
                         0, 0, 0)
    stride = size * 4
    rows = []
    for y in range(size - 1, -1, -1):
        line = rgba[y * stride:(y + 1) * stride]
        rows.append(bytes(b for x in range(size)
                          for b in (line[x * 4 + 2], line[x * 4 + 1],
                                    line[x * 4], line[x * 4 + 3])))
    mask_stride = ((size + 31) // 32) * 4
    mask = b""
    for y in range(size - 1, -1, -1):
        bits = bytearray(mask_stride)
        for x in range(size):
            if rgba[(y * size + x) * 4 + 3] == 0:
                bits[x // 8] |= 0x80 >> (x % 8)
        mask += bytes(bits)
    return header + b"".join(rows) + mask


def ico(images):
    entries = b""
    payload = b""
    offset = 6 + 16 * len(images)
    for size, data in images:
        entries += struct.pack("<BBBBHHII", size % 256, size % 256, 0, 0, 1,
                               32, len(data), offset + len(payload))
        payload += data
    return struct.pack("<HHH", 0, 1, len(images)) + entries + payload


def icns(images):
    body = b"".join(kind + struct.pack(">I", len(data) + 8) + data
                    for kind, data in images)
    return b"icns" + struct.pack(">I", len(body) + 8) + body


def svg():
    parts = []
    for kind, geometry, color in shapes():
        fill = color if len(color) == 7 else color[:7]
        opacity = ("" if len(color) == 7 else
                   ' fill-opacity="%.2f"' % (int(color[7:9], 16) / 255))
        if kind == "rect":
            x0, y0, x1, y1 = geometry
            parts.append('<rect x="%g" y="%g" width="%g" height="%g" '
                         'fill="%s"%s/>' % (x0, y0, x1 - x0, y1 - y0, fill,
                                            opacity))
        elif kind == "rrect":
            x0, y0, x1, y1, r = geometry
            parts.append('<rect x="%g" y="%g" width="%g" height="%g" rx="%g" '
                         'fill="%s"%s/>' % (x0, y0, x1 - x0, y1 - y0, r, fill,
                                            opacity))
        elif kind == "circle":
            cx, cy, r = geometry
            parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s"%s/>' %
                         (cx, cy, r, fill, opacity))
        elif kind == "ring":
            cx, cy, outer, inner = geometry
            parts.append('<circle cx="%g" cy="%g" r="%g" fill="none" '
                         'stroke="%s" stroke-width="%g"/>' %
                         (cx, cy, (outer + inner) / 2, fill, outer - inner))
        else:
            points = " ".join("%.1f,%.1f" % point for point in geometry)
            parts.append('<polygon points="%s" fill="%s"%s/>' %
                         (points, fill, opacity))
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="1024" '
            'height="1024" viewBox="0 0 1024 1024">\n'
            '<title>CXLEViewer</title><desc>Document with a L monogram</desc>\n' + "\n".join(parts) +
            "\n</svg>\n")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rendered = {}
    for size in SIZES:
        rendered[size] = render(size)
        (OUT / ("%s-%d.png" % (NAME, size))).write_bytes(
            png(size, rendered[size]))
        print("rendered %dx%d" % (size, size))
    (OUT / (NAME + ".ico")).write_bytes(ico([
        (size, png(size, rendered[size]) if size >= ICO_PNG_FROM
         else dib(size, rendered[size])) for size in ICO_SIZES]))
    (OUT / (NAME + ".icns")).write_bytes(icns([
        (kind, png(size, rendered[size])) for size, kind in ICNS_TYPES]))
    (OUT / (NAME + ".svg")).write_text(svg(), encoding="utf-8")
    print("icons written to", OUT)


if __name__ == "__main__":
    main()
