#!/usr/bin/env python3
"""Картинки In-App Events для App Store: карточка 1920x1080 и страница 1080x1920 на каждое событие.

    python3 tools/event_media.py <папка Sprites> <куда положить>

Фон - кусок карты деревни (map_bg), спереди крупно предметы события. Текста нет: название и описание
App Store пишет поверх сам. Спрайты из пака в репозитории не лежат, поэтому картинки собираются в CI
из расшифрованного Art/sprites.enc. Ключи событий - поле art в docs/listing/events.json.
"""
import os, random, sys
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_icon import big, outline, sparkle  # noqa: E402

# событие -> (спрайты спереди, оттенок поверх карты (r, g, b, a), ночь со светлячками)
ARTS = {
    "harvest": (["decor_nest", "garden_pumpkin", "orchard_apple"], (255, 170, 60, 70), False),
    "lanterns": (["decor_lamp_hanging", "decor_lantern", "quarry_lantern"], (20, 24, 70, 150), True),
    "lights": (["decor_lamp_double", "decor_flowers_big", "decor_lamp_hanging"], (24, 30, 80, 140), True),
    "fair": (["decor_garland", "decor_stall_blue", "decor_scarecrow"], (255, 120, 90, 60), False),
}
SIZES = {"card": (1920, 1080), "details": (1080, 1920)}


def background(sprites, size, tint, seed):
    """Кусок карты деревни, увеличенный без сглаживания, с оттенком события."""
    w, h = size
    m = Image.open(os.path.join(sprites, "map_bg.png")).convert("RGBA")
    k = max(2, -(-max(w, h) // min(m.width, m.height)) + 1)
    rnd = random.Random(seed)
    cw, ch = -(-w // k), -(-h // k)
    x = rnd.randint(0, max(0, m.width - cw))
    y = rnd.randint(0, max(0, m.height - ch))
    im = big(m.crop((x, y, x + cw, y + ch)), k).crop((0, 0, w, h))
    im.alpha_composite(Image.new("RGBA", (w, h), tint))
    return im


def glow(im, cx, cy, r, color, alpha, blur):
    g = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ImageDraw.Draw(g).ellipse([cx - r, cy - r, cx + r, cy + r], fill=color + (alpha,))
    im.alpha_composite(g.filter(ImageFilter.GaussianBlur(blur)))


def fireflies(im, n, seed):
    rnd = random.Random(seed)
    g = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(g)
    for _ in range(n):
        x, y, r = rnd.randint(0, im.width), rnd.randint(0, im.height), rnd.randint(6, 12)
        d.ellipse([x - r * 3, y - r * 3, x + r * 3, y + r * 3], fill=(255, 220, 110, 70))
        d.ellipse([x - r // 2, y - r // 2, x + r // 2, y + r // 2], fill=(255, 250, 210, 255))
    im.alpha_composite(g.filter(ImageFilter.GaussianBlur(3)))


def render(sprites, art, kind):
    keys, tint, night = ARTS[art]
    w, h = SIZES[kind]
    im = background(sprites, (w, h), tint, f"{art}-{kind}")
    if night:
        fireflies(im, 26 if kind == "card" else 30, art)
    items = [Image.open(os.path.join(sprites, f"{k}.png")).convert("RGBA") for k in keys]
    # ряд из трех предметов, средний крупнее. На странице ряд в нижней половине:
    # верх страницы App Store закрывает названием события
    gap = int(w * 0.04)
    cell = (w * 0.86 - 2 * gap) / 3.4
    limit = h * 0.42 if kind == "card" else h * 0.2
    scaled = []
    for i, sp in enumerate(items):
        box = cell * (1.4 if i == 1 else 1.0)
        k = max(2, int(min(box / sp.width, limit * (1.0 if i == 1 else 0.75) / sp.height)))
        scaled.append(outline(big(sp, k), max(6, k)))
    cx, cy = w // 2, int(h * (0.55 if kind == "card" else 0.7))
    glow(im, cx, cy, int(min(w, h) * 0.42), (255, 236, 170), 200 if night else 150, 80)
    total = sum(s.width for s in scaled) + gap * (len(scaled) - 1)
    x = cx - total // 2
    for i, s in enumerate(scaled):
        lift = -int(h * 0.04) if i == 1 else 0
        im.alpha_composite(s, (x, cy - s.height // 2 + lift))
        x += s.width + gap
    for fx, fy, s in ((0.12, 0.18, 0.05), (0.86, 0.14, 0.04), (0.78, 0.82, 0.035), (0.2, 0.86, 0.03)):
        sparkle(im, int(w * fx), int(h * fy), int(min(w, h) * s))
    return im.convert("RGB")


def main():
    sprites, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    for art in ARTS:
        for kind in SIZES:
            render(sprites, art, kind).save(os.path.join(out, f"{art}_{kind}.png"))
    print(f"{len(ARTS) * len(SIZES)} картинок в {out}")


if __name__ == "__main__":
    main()
