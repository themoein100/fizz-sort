#!/usr/bin/env python3
"""Draw the UI sprites in Fizz sort/Resources from scratch.

Every button, coin, gem and panel is plain vector-style geometry, so the set is
original, reproducible and free to ship with the source:

    python3 Tools/draw_ui_sprites.py        # needs Pillow
"""

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "Fizz sort" / "Resources"
SS = 4  # supersampling factor

GOLD, GOLD_LIGHT, GOLD_DARK = (238, 191, 84), (255, 228, 150), (150, 98, 28)
RED, RED_DARK = (190, 40, 52), (116, 16, 32)
INK = (60, 14, 22)
CREAM = (250, 232, 184)


def canvas(edge):
    return Image.new("RGBA", (edge * SS, edge * SS), (0, 0, 0, 0))


def gradient(size, top, bottom):
    strip = Image.new("RGB", (1, size))
    for y in range(size):
        t = y / max(1, size - 1)
        strip.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return strip.resize((size, size)).convert("RGBA")


def fill(image, top, bottom, paint):
    """Paint a shape (drawn by `paint(draw)` into a mask) with a vertical gradient."""
    mask = Image.new("L", image.size, 0)
    paint(ImageDraw.Draw(mask))
    image.paste(gradient(image.width, top, bottom), (0, 0), mask)


def save(image, name, edge):
    image.resize((edge, edge), Image.LANCZOS).save(OUT / f"{name}.png", optimize=True)


def box(size, cx, cy, rx, ry=None):
    ry = rx if ry is None else ry
    return [size * (cx - rx), size * (cy - ry), size * (cx + rx), size * (cy + ry)]


def poly(size, points):
    return [(size * x, size * y) for x, y in points]


# MARK: Round buttons

def plate(edge=256):
    image = canvas(edge)
    s = image.width
    fill(image, GOLD_DARK, INK, lambda d: d.ellipse(box(s, .5, .5, .46), fill=255))
    fill(image, GOLD_LIGHT, GOLD_DARK, lambda d: d.ellipse(box(s, .5, .5, .445), fill=255))
    fill(image, RED_DARK, RED_DARK, lambda d: d.ellipse(box(s, .5, .5, .375), fill=255))
    fill(image, (222, 66, 72), RED, lambda d: d.ellipse(box(s, .5, .5, .355), fill=255))
    shine = Image.new("RGBA", image.size, (0, 0, 0, 0))
    ImageDraw.Draw(shine).ellipse(box(s, .5, .31, .25, .13), fill=(255, 255, 255, 70))
    return Image.alpha_composite(image, shine.filter(ImageFilter.GaussianBlur(s * .02)))


def button(name, glyph):
    image = plate()
    s = image.width
    mask = Image.new("L", image.size, 0)
    glyph(ImageDraw.Draw(mask), s)
    outline = mask.filter(ImageFilter.GaussianBlur(s * .012)).point(lambda v: 255 if v > 20 else 0)
    image.paste(Image.new("RGBA", image.size, INK + (255,)), (0, 0), outline)
    image.paste(gradient(s, GOLD_LIGHT, GOLD), (0, 0), mask)
    save(image, name, 256)


def g_play(d, s):
    d.polygon(poly(s, [(.42, .34), (.42, .66), (.69, .5)]), fill=255)


def g_home(d, s):
    d.polygon(poly(s, [(.5, .3), (.28, .5), (.72, .5)]), fill=255)
    d.rectangle([s * .35, s * .48, s * .65, s * .67], fill=255)
    d.rectangle([s * .455, s * .55, s * .545, s * .67], fill=0)


def g_close(d, s):
    w = int(s * .085)
    for a, b in (((.38, .38), (.62, .62)), ((.62, .38), (.38, .62))):
        d.line(poly(s, [a, b]), fill=255, width=w)
        for x, y in (a, b):
            d.ellipse(box(s, x, y, .0425), fill=255)


def g_settings(d, s):
    for i in range(8):
        a = i * math.pi / 4
        pts = [(-.045, .12), (.045, .12), (.035, .215), (-.035, .215)]
        d.polygon(poly(s, [(.5 + x * math.cos(a) - y * math.sin(a),
                            .5 + x * math.sin(a) + y * math.cos(a)) for x, y in pts]), fill=255)
    d.ellipse(box(s, .5, .5, .155), fill=255)
    d.ellipse(box(s, .5, .5, .065), fill=0)


def g_gift(d, s):
    d.rectangle([s * .34, s * .5, s * .66, s * .68], fill=255)
    d.rectangle([s * .31, s * .42, s * .69, s * .485], fill=255)
    d.rectangle([s * .475, s * .42, s * .525, s * .68], fill=0)
    for cx in (.435, .565):
        d.ellipse(box(s, cx, .365, .065, .05), outline=255, width=int(s * .028))


def g_trophy(d, s):
    for cx in (.385, .615):
        d.ellipse(box(s, cx, .4, .07), outline=255, width=int(s * .028))
    d.pieslice(box(s, .5, .34, .13, .2), 0, 180, fill=255)
    d.rectangle([s * .37, s * .315, s * .63, s * .345], fill=255)
    d.rectangle([s * .475, s * .52, s * .525, s * .63], fill=255)
    d.rectangle([s * .4, s * .625, s * .6, s * .675], fill=255)


def g_scroll(d, s):
    d.rectangle([s * .365, s * .33, s * .635, s * .67], fill=255)
    for y in (.33, .67):
        d.rounded_rectangle([s * .325, s * (y - .035), s * .675, s * (y + .035)], s * .035, fill=255)
    for y in (.435, .5, .565):
        d.rectangle([s * .42, s * (y - .011), s * .58, s * (y + .011)], fill=0)


# MARK: Everything else

def arrow(name, flip):
    image = canvas(128)
    s = image.width
    for inset, top, bottom in ((0, INK, INK), (.035, GOLD_LIGHT, GOLD)):
        pts = [(.68 - inset * .7, .14 + inset * 1.7), (.2 + inset * 1.6, .5), (.68 - inset * .7, .86 - inset * 1.7)]
        if flip:
            pts = [(1 - x, y) for x, y in pts]
        fill(image, top, bottom, lambda d, p=pts: d.polygon(poly(s, p), fill=255))
    save(image, name, 128)


def draw_coin(image, cx, cy, r):
    s = image.width
    fill(image, GOLD_DARK, INK, lambda d: d.ellipse(box(s, cx, cy, r), fill=255))
    fill(image, GOLD_LIGHT, GOLD, lambda d: d.ellipse(box(s, cx, cy, r * .92), fill=255))
    fill(image, GOLD_DARK, GOLD_DARK, lambda d: d.ellipse(box(s, cx, cy, r * .7), fill=255))
    fill(image, GOLD, GOLD_LIGHT, lambda d: d.ellipse(box(s, cx, cy, r * .63), fill=255))
    star = [(cx + r * k * math.sin(i * math.pi / 5), cy - r * k * math.cos(i * math.pi / 5))
            for i in range(10) for k in [(.42 if i % 2 == 0 else .18)]]
    fill(image, GOLD_DARK, GOLD_DARK, lambda d: d.polygon(poly(s, star), fill=255))


def coins():
    image = canvas(128)
    draw_coin(image, .5, .5, .46)
    save(image, "ui_coin", 128)
    image = canvas(192)
    for cx, cy in ((.32, .36), (.68, .36), (.5, .62)):
        draw_coin(image, cx, cy, .29)
    save(image, "ui_coin_stack", 192)


def gem():
    image = canvas(192)
    s = image.width

    def heart(scale, grow):
        def paint(d):
            r = .215 * scale + grow
            for cx in (.5 - .19 * scale, .5 + .19 * scale):
                d.ellipse(box(s, cx, .37, r), fill=255)
            d.polygon(poly(s, [(.5 - .385 * scale - grow, .455), (.5 + .385 * scale + grow, .455),
                               (.5, .455 + .42 * scale + grow * 1.4)]), fill=255)
            d.rectangle([s * .4, s * .35, s * .6, s * .5], fill=255)
        return paint

    fill(image, INK, INK, heart(1, .025))
    fill(image, (255, 106, 118), (186, 18, 52), heart(1, 0))
    shine = Image.new("RGBA", image.size, (0, 0, 0, 0))
    ImageDraw.Draw(shine).ellipse(box(s, .31, .31, .075, .05), fill=(255, 255, 255, 190))
    save(Image.alpha_composite(image, shine.filter(ImageFilter.GaussianBlur(s * .008))), "ui_gem", 192)


def lock():
    image = canvas(256)
    s = image.width
    d = ImageDraw.Draw(image)
    d.arc(box(s, .5, .37, .2, .25), 180, 360, fill=INK + (255,), width=int(s * .1))
    d.arc(box(s, .5, .37, .18, .23), 180, 360, fill=(196, 206, 218, 255), width=int(s * .06))
    for x in (.35, .65):
        d.rectangle([s * (x - .05), s * .36, s * (x + .05), s * .5], fill=INK + (255,))
        d.rectangle([s * (x - .03), s * .36, s * (x + .03), s * .5], fill=(196, 206, 218, 255))
    fill(image, INK, INK, lambda m: m.rounded_rectangle([s * .2, s * .43, s * .8, s * .92], s * .08, fill=255))
    fill(image, GOLD_LIGHT, GOLD, lambda m: m.rounded_rectangle([s * .225, s * .455, s * .775, s * .895], s * .06, fill=255))
    d.ellipse(box(s, .5, .63, .06), fill=INK + (255,))
    d.polygon(poly(s, [(.475, .65), (.525, .65), (.545, .79), (.455, .79)]), fill=INK + (255,))
    save(image, "ui_lock", 256)


def potion(name, light, dark):
    image = canvas(256)
    s = image.width
    fill(image, INK, INK, lambda d: (d.ellipse(box(s, .5, .64, .31), fill=255),
                                     d.rectangle([s * .385, s * .17, s * .615, s * .5], fill=255)))
    fill(image, (226, 244, 250), (170, 205, 222),
         lambda d: (d.ellipse(box(s, .5, .64, .285), fill=255),
                    d.rectangle([s * .41, s * .2, s * .59, s * .5], fill=255)))
    fill(image, light, dark, lambda d: d.chord(box(s, .5, .64, .25), -15, 195, fill=255))
    fill(image, (196, 140, 84), (128, 80, 42),
         lambda d: d.rounded_rectangle([s * .4, s * .07, s * .6, s * .23], s * .025, fill=255))
    fill(image, GOLD_LIGHT, GOLD_DARK,
         lambda d: d.rounded_rectangle([s * .365, s * .225, s * .635, s * .285], s * .025, fill=255))
    shine = Image.new("RGBA", image.size, (0, 0, 0, 0))
    q = ImageDraw.Draw(shine)
    q.ellipse(box(s, .385, .55, .035, .08), fill=(255, 255, 255, 190))
    for x, y, r in ((.55, .74, .025), (.62, .68, .017), (.47, .8, .016)):
        q.ellipse(box(s, x, y, r), fill=(255, 255, 255, 130))
    save(Image.alpha_composite(image, shine.filter(ImageFilter.GaussianBlur(s * .004))), name, 256)


def panel(name, edge, aspect):
    """A deep-water card with an aqua keyline. `aspect` is width over height."""
    image = canvas(edge)
    s = image.width
    half_w, half_h = .485 * min(1, aspect), .485 * min(1, 1 / aspect)

    def card(inset, radius):
        return lambda d: d.rounded_rectangle(
            [s * (.5 - half_w + inset), s * (.5 - half_h + inset),
             s * (.5 + half_w - inset), s * (.5 + half_h - inset)], s * radius, fill=255)

    fill(image, (6, 31, 41), (6, 31, 41), card(0, .09))
    fill(image, (13, 232, 209), (9, 140, 140), card(.012, .08))
    fill(image, (16, 84, 104), (7, 44, 58), card(.022, .07))
    save(image, name, edge)


def main():
    save(plate(), "ui_btn_blank", 256)
    for name, glyph in (("play", g_play), ("home", g_home), ("close", g_close),
                        ("settings", g_settings), ("gift", g_gift),
                        ("trophy", g_trophy), ("scroll", g_scroll)):
        button(f"ui_btn_{name}", glyph)
    arrow("ui_arrow_left", False)
    arrow("ui_arrow_right", True)
    coins()
    gem()
    lock()
    potion("ui_potion_red", (255, 92, 104), (176, 16, 48))
    potion("ui_potion_teal", (72, 236, 214), (10, 124, 140))
    panel("ui_panel_square", 512, 519 / 504)
    panel("ui_panel_tall", 640, 637 / 843)


if __name__ == "__main__":
    main()
