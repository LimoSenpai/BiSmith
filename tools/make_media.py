"""Draws BiSmith's small images and its icon (needs: pip install pillow).

stone.png, corner-glow.png and switch-*.png are Craftwright's own art, made by
scripts/make_craftwright_textures.py in the workspace.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
MEDIA = ROOT / "Media"
N = 512  # drawn large, saved small


def white(draw_shape, size, name):
    mask = Image.new("L", (N, N))
    draw_shape(ImageDraw.Draw(mask))
    image = Image.new("RGBA", (N, N), (255, 255, 255, 255))
    image.putalpha(mask)
    image.resize((size, size), Image.LANCZOS).save(MEDIA / name)


def bars(boxes):
    def shape(d):
        for box in boxes:
            d.rectangle([v * 32 for v in box], fill=255)
    return shape


# Slim list, character sheet and wide table, on a grid of 16
white(bars([(4, y, 12, y + 1.4) for y in (2, 5.2, 8.4, 11.6)]), 32, "view-slim.png")
white(bars([(x, y, x + 5, y + 3) for x in (2, 9) for y in (2, 6.5, 11)]), 32, "view-sheet.png")
white(bars([(1, y, 15, y + 1.4) for y in (3, 7.3, 11.6)] + [(5.5, 3, 6.5, 13)]), 32, "view-table.png")
white(lambda d: d.ellipse((24, 24, 488, 488), fill=255), 32, "dot.png")
white(lambda d: d.ellipse((24, 24, 488, 488), outline=255, width=92), 32, "ring.png")


def tick(d):  # A thin ring with a check mark in it
    d.ellipse((8, 8, 504, 504), outline=255, width=44)
    d.line([(128, 268), (222, 362), (390, 172)], fill=255, width=76, joint="curve")


white(tick, 32, "tick.png")
white(lambda d: d.polygon([(256, 40), (472, 270), (330, 270), (330, 472), (182, 472), (182, 270), (40, 270)], fill=255), 32, "up.png")


def cog(d):
    points = []
    for i in range(8 * 4):  # Eight teeth, each with an outer and an inner edge
        r = 236 if i % 4 < 2 else 172
        a = math.pi * 2 * (i + (0.15 if i % 2 else -0.15)) / 32
        points.append((256 + r * math.cos(a), 256 + r * math.sin(a)))
    d.polygon(points, fill=255)
    d.ellipse((180, 180, 332, 332), fill=0)


white(cog, 32, "options.png")


def gradient(top, bottom):
    strip = Image.new("RGBA", (1, N))
    for y in range(N):
        strip.putpixel((0, y), tuple(round(a + (b - a) * y / (N - 1)) for a, b in zip(top, bottom)) + (255,))
    return strip.resize((N, N))


def paint(image, draw_shape, top, bottom):
    mask = Image.new("L", (N, N))
    draw_shape(ImageDraw.Draw(mask))
    image.paste(gradient(top, bottom), (0, 0), mask)


# An anvil with a spark, on the same tile as the suit's other icons
light, dark = (255, 176, 104), (206, 84, 28)
icon = Image.new("RGBA", (N, N))
paint(icon, lambda d: d.rounded_rectangle((8, 8, 503, 503), 92, fill=255), light, dark)
paint(icon, lambda d: d.rounded_rectangle((38, 38, 473, 473), 66, fill=255), (46, 40, 36), (19, 15, 12))


def anvil(d):
    d.polygon([(96, 236), (176, 236), (176, 220), (412, 220), (412, 262), (330, 300), (304, 300),
               (304, 340), (360, 372), (360, 404), (152, 404), (152, 372), (208, 340), (208, 300),
               (176, 292)], fill=255)


def spark(d):
    points = []
    for i in range(8):
        r, a = (74 if i % 2 == 0 else 20), math.pi * i / 4 - math.pi / 2
        points.append((292 + r * math.cos(a), 138 + r * math.sin(a)))
    d.polygon(points, fill=255)


# The minimap button cuts the corners off, so its picture has the same art without the frame
minimap = gradient((46, 40, 36), (19, 15, 12))
for image in (icon, minimap):
    paint(image, anvil, light, dark)
    paint(image, spark, (255, 240, 200), (255, 190, 110))
minimap.crop((40, 40, 472, 472)).resize((64, 64), Image.LANCZOS).save(MEDIA / "minimap.tga")
icon.resize((64, 64), Image.LANCZOS).save(ROOT / "icon.tga")
