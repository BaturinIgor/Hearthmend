#!/usr/bin/env python3
"""Иконки приложения 1024x1024.

    python3 tools/make_icon.py <out.png> [папка Cute_Fantasy] [--alt]

С паком: основная - деревня-диорама на островке посреди голубой воды (дом, деревья, колодец, цветы),
--alt - большая тыква на солнечных лучах (альтернативная иконка для A/B-теста страницы в App Store).
Обе кладутся в зашифрованный архив, CI подставляет их в AppIcon и AppIconAlt.
Без пака: своя простая пиксельная иконка, она лежит в репозитории.
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sprites as SP  # noqa: E402

S = 1024
HOUSE = "Buildings/Buildings/Houses/Wood/House_1_Wood_Red_Red.png"


def gradient(top, bottom):
    im = Image.new("RGB", (S, S))
    d = ImageDraw.Draw(im)
    for y in range(S):
        t = y / (S - 1)
        d.line([(0, y), (S, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    return im.convert("RGBA")


def sprite(pack, key):
    """Спрайт предмета из таблицы sprites.py; еда без белой обводки иконок."""
    spec = SP.SPRITES[key]
    if spec[0] == "px":
        _, f, x0, y0, x1, y1 = spec
        im = Image.open(os.path.join(pack, f)).convert("RGBA").crop((x0, y0, x1, y1))
    else:
        f, c, r, w, h = spec
        if f == SP.FOOD:
            f = "Icons/No Outline/Food_Icons_NO_Outline.png"
        im = Image.open(os.path.join(pack, f)).convert("RGBA").crop((c * 16, r * 16, (c + w) * 16, (r + h) * 16))
    return im.crop(im.getbbox())


def big(im, k):
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def outline(sp, k, color=(40, 22, 30, 255)):
    """Толстая темная обводка: силуэт читается и на маленькой иконке в поиске."""
    a = sp.split()[3].point(lambda v: 255 if v > 0 else 0)
    o = Image.new("RGBA", (sp.width + 2 * k, sp.height + 2 * k), (0, 0, 0, 0))
    mask = Image.new("L", o.size, 0)
    step = max(1, k // 3)
    for dx in range(-k, k + 1, step):
        for dy in range(-k, k + 1, step):
            if dx * dx + dy * dy <= k * k:
                mask.paste(a, (k + dx, k + dy), a)
    o.paste(Image.new("RGBA", o.size, color), (0, 0), mask)
    o.alpha_composite(sp, (k, k))
    return o


def glow(im, cx, cy, r, color, alpha, blur):
    g = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(g).ellipse([cx - r, cy - r, cx + r, cy + r], fill=color + (alpha,))
    im.alpha_composite(g.filter(ImageFilter.GaussianBlur(blur)))


def sparkle(im, cx, cy, s, color=(255, 255, 230)):
    ImageDraw.Draw(im).polygon([(cx, cy - s), (cx + s * 0.22, cy - s * 0.22), (cx + s, cy), (cx + s * 0.22, cy + s * 0.22),
                                (cx, cy + s), (cx - s * 0.22, cy + s * 0.22), (cx - s, cy), (cx - s * 0.22, cy - s * 0.22)],
                               fill=color)


def lit_house(pack):
    """Дом из пака с теплым светом в окнах (голубое стекло -> янтарь)."""
    h = Image.open(os.path.join(pack, HOUSE)).convert("RGBA")
    h = h.crop(h.getbbox())
    px = h.load()
    for y in range(h.height):
        for x in range(h.width):
            r, g, b, a = px[x, y]
            if a and b > 150 and b > r + 60:
                px[x, y] = (255, 214 if b > 200 else 170, 90 if b > 200 else 60, a)
    return h


def island(pack):
    """Основная: деревня на островке. Ярко, сразу видно «строим свою деревню»."""
    im = gradient((90, 190, 240), (60, 140, 220))
    d = ImageDraw.Draw(im)
    d.ellipse([90, 560, 934, 1010], fill=(60, 120, 190))
    d.ellipse([70, 480, 954, 940], fill=(150, 110, 70))
    d.ellipse([70, 440, 954, 880], fill=(116, 190, 84))
    d.ellipse([140, 470, 884, 840], fill=(132, 204, 96))
    tree = sprite(pack, "orchard_tree")
    items = [(outline(big(tree, 6), 10), 90, 720), (outline(big(lit_house(pack), 5), 10), 330, 790),
             (outline(big(tree, 5), 10), 640, 700), (outline(big(sprite(pack, "garden_well"), 5), 10), 700, 830)]
    for sp, x, bottom in sorted(items, key=lambda t: t[2]):
        im.alpha_composite(sp, (x, bottom - sp.height))
    flower = outline(big(sprite(pack, "apiary_flower"), 7), 6)
    for x, y in ((220, 780), (600, 820), (820, 740)):
        im.alpha_composite(flower, (x, y))
    for cx, cy, s in ((180, 170, 70), (830, 140, 55), (520, 90, 40)):
        sparkle(im, cx, cy, s)
    return im


def pumpkin(pack):
    """Альтернативная: слияние на солнечных лучах, две маленькие тыквы и большая."""
    im = Image.new("RGBA", (S, S), (255, 168, 40, 255))
    d = ImageDraw.Draw(im)
    cx, cy, n = S // 2, 560, 18
    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * i / n + math.pi / n
        d.polygon([(cx, cy), (cx + 2000 * math.cos(a0), cy + 2000 * math.sin(a0)),
                   (cx + 2000 * math.cos(a1), cy + 2000 * math.sin(a1))], fill=(255, 196, 70, 255))
    glow(im, cx, cy, 300, (255, 250, 200), 255, 70)
    p = sprite(pack, "garden_pumpkin")
    main = outline(big(p, 36), 18)
    im.alpha_composite(main, ((S - main.width) // 2, 590 - main.height // 2))
    small = outline(big(p, 14), 10)
    im.alpha_composite(small, (60, 70))
    im.alpha_composite(small.transpose(Image.FLIP_LEFT_RIGHT), (S - 60 - small.width, 70))
    for x, y, s in ((300, 260, 60), (740, 250, 60), (180, 820, 50), (860, 780, 70)):
        sparkle(im, x, y, s)
    return im


def own_house():
    """Простой пиксельный домик без пака (16x16, масштаб x40)."""
    im = gradient((90, 190, 240), (60, 140, 220))
    px = [
        "......RR........",
        ".....RRRR.......",
        "....RRRRRR..CC..",
        "...RRRRRRRR.CC..",
        "..RRRRRRRRRRCC..",
        ".RRRRRRRRRRRRR..",
        "RRRRRRRRRRRRRRR.",
        ".WWWWWWWWWWWWW..",
        ".WWWBBWWWWBBWW..",
        ".WWWBBWWWWBBWW..",
        ".WWWWWWDDWWWWW..",
        ".WWWWWWDDWWWWW..",
        ".WWWWWWDDWWWWW..",
        "GGGGGGGGGGGGGGGG",
    ]
    colors = {"R": (196, 72, 60), "C": (120, 90, 70), "W": (186, 134, 86), "B": (255, 214, 90),
              "D": (110, 70, 40), "G": (90, 150, 64)}
    k = 40
    ox, oy = (S - 16 * k) // 2 + 20, 300
    d = ImageDraw.Draw(im)
    for y, row in enumerate(px):
        for x, ch in enumerate(row):
            if ch in colors:
                d.rectangle([ox + x * k, oy + y * k, ox + (x + 1) * k - 1, oy + (y + 1) * k - 1], fill=colors[ch])
    return im


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    out, pack = args[0], (args[1] if len(args) > 1 else None)
    if pack:
        im = pumpkin(pack) if "--alt" in sys.argv else island(pack)
    else:
        im = own_house()
    im.convert("RGB").save(out)


if __name__ == "__main__":
    main()
