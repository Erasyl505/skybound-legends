# Иконка игры: древняя золотая буква «S» в каменном медальоне, вокруг — маленькие летающие острова.
# Запуск: python tools/make_icon.py  → icon.png (512) и icon.ico (16–256) в корне проекта.
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

N = 1024
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT = "C:/Windows/Fonts/BOOKOSB.TTF"
rnd = random.Random(7)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def radial_bg():
    img = Image.new("RGBA", (N, N))
    px = img.load()
    c = N / 2
    for y in range(N):
        for x in range(N):
            d = math.hypot(x - c, y - c * 0.92) / (N * 0.55)
            t = min(1.0, d)
            col = lerp((70, 92, 150), (12, 14, 34), t ** 0.8)
            px[x, y] = col + (255,)
    return img


def circle_mask(r, cx=N / 2, cy=N / 2, blur=0):
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    return m.filter(ImageFilter.GaussianBlur(blur)) if blur else m


def island(draw, cx, cy, w, seed):
    r = random.Random(seed)
    h = w * 0.9
    # каменное «корневище» острова (зубчатый конус вниз)
    pts = [(cx - w / 2, cy)]
    steps = 7
    for i in range(1, steps):
        t = i / steps
        x = cx - w / 2 + w * t
        depth = h * (1 - abs(t - 0.5) * 2) ** 0.7 * r.uniform(0.75, 1.05)
        pts.append((x, cy + depth))
    pts.append((cx + w / 2, cy))
    draw.polygon(pts, fill=(86, 66, 52, 255))
    # тень на правой стороне
    sh = [(cx, cy)] + [p for p in pts if p[0] >= cx] + [(cx + w / 2, cy)]
    draw.polygon(sh, fill=(58, 44, 38, 255))
    # пласты породы
    for k in range(3):
        yy = cy + h * (0.18 + k * 0.17)
        draw.line((cx - w * (0.36 - k * 0.09), yy, cx + w * (0.34 - k * 0.08), yy + w * 0.02), fill=(110, 86, 66, 255), width=max(2, int(w * 0.025)))
    # травяная шапка
    draw.ellipse((cx - w / 2 - w * 0.04, cy - w * 0.13, cx + w / 2 + w * 0.04, cy + w * 0.1), fill=(74, 140, 70, 255))
    draw.ellipse((cx - w * 0.42, cy - w * 0.12, cx + w * 0.3, cy + w * 0.02), fill=(108, 176, 88, 255))
    # деревца
    for k in range(r.randint(1, 3)):
        tx = cx + r.uniform(-w * 0.3, w * 0.3)
        ts = w * r.uniform(0.13, 0.2)
        draw.rectangle((tx - ts * 0.1, cy - ts * 1.2, tx + ts * 0.1, cy - w * 0.02), fill=(70, 48, 34, 255))
        draw.ellipse((tx - ts * 0.55, cy - ts * 2.0, tx + ts * 0.55, cy - ts * 0.9), fill=(40, 100, 52, 255))
        draw.ellipse((tx - ts * 0.4, cy - ts * 1.95, tx + ts * 0.25, cy - ts * 1.3), fill=(70, 140, 70, 255))
    # водопадик у части островов
    if seed % 2 == 0:
        x = cx + w * 0.32
        draw.line((x, cy, x - w * 0.02, cy + h * 0.75), fill=(170, 215, 240, 200), width=max(2, int(w * 0.04)))


def main():
    img = radial_bg()
    # звёзды
    d = ImageDraw.Draw(img)
    for _ in range(160):
        x, y = rnd.uniform(0, N), rnd.uniform(0, N)
        s = rnd.choice([1, 1, 2, 2, 3])
        a = rnd.randint(120, 255)
        d.ellipse((x - s, y - s, x + s, y + s), fill=(255, 245, 220, a))
    # лунное сияние за буквой
    glow = Image.new("RGBA", (N, N), (255, 214, 140, 0))
    glow.putalpha(circle_mask(N * 0.27, cy=N * 0.47, blur=90).point(lambda v: int(v * 0.55)))
    img = Image.alpha_composite(img, glow)

    # маленькие летающие острова вокруг буквы
    isl = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    di = ImageDraw.Draw(isl)
    for (cx, cy, w, seed) in [(205, 250, 150, 2), (820, 215, 120, 3), (150, 600, 105, 4), (870, 640, 140, 6), (300, 845, 95, 5), (735, 860, 85, 8)]:
        island(di, cx, cy, w, seed)
    sh = isl.split()[3].filter(ImageFilter.GaussianBlur(10))
    shadow = Image.new("RGBA", (N, N), (5, 5, 20, 0))
    shadow.putalpha(sh.point(lambda v: int(v * 0.6)))
    img = Image.alpha_composite(img, ImageChops.offset(shadow, 8, 14))
    img = Image.alpha_composite(img, isl)

    # буква S: маска
    font = ImageFont.truetype(FONT, 760)
    m = Image.new("L", (N, N), 0)
    dm = ImageDraw.Draw(m)
    bb = dm.textbbox((0, 0), "S", font=font)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    dm.text(((N - tw) / 2 - bb[0], (N - th) / 2 - bb[1] - 10), "S", font=font, fill=255)
    # внешнее золотое свечение
    og = Image.new("RGBA", (N, N), (255, 190, 90, 0))
    og.putalpha(m.filter(ImageFilter.MaxFilter(31)).filter(ImageFilter.GaussianBlur(26)).point(lambda v: int(v * 0.75)))
    img = Image.alpha_composite(img, og)
    # тёмная каменная обводка
    outline = m.filter(ImageFilter.MaxFilter(25))
    ol = Image.new("RGBA", (N, N), (34, 22, 14, 255))
    ol.putalpha(outline)
    img = Image.alpha_composite(img, ol)
    # заливка: вертикальный градиент старого золота
    fill = Image.new("RGBA", (N, N))
    pf = fill.load()
    for y in range(N):
        t = y / N
        if t < 0.5:
            col = lerp((255, 236, 170), (222, 168, 70), t / 0.5)
        else:
            col = lerp((222, 168, 70), (128, 78, 30), (t - 0.5) / 0.5)
        for x in range(N):
            pf[x, y] = col + (255,)
    # «древность»: шум и выбоины
    noise = Image.effect_noise((N, N), 60).filter(ImageFilter.GaussianBlur(1.6))
    noise = noise.point(lambda v: 170 + int((v - 128) * 0.7))
    fill = ImageChops.multiply(fill, Image.merge("RGBA", (noise, noise, noise, Image.new("L", (N, N), 255))))
    # фаска: светлая кромка сверху-слева, тень снизу-справа
    inner = m.filter(ImageFilter.GaussianBlur(6))
    hi = ImageChops.subtract(inner, ImageChops.offset(inner, 7, 7))
    lo = ImageChops.subtract(inner, ImageChops.offset(inner, -7, -7))
    letter = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    letter.paste(fill, (0, 0), m)
    hl = Image.new("RGBA", (N, N), (255, 250, 220, 0))
    hl.putalpha(ImageChops.multiply(hi.point(lambda v: min(255, v * 3)), m))
    dk = Image.new("RGBA", (N, N), (60, 30, 10, 0))
    dk.putalpha(ImageChops.multiply(lo.point(lambda v: min(255, v * 3)), m))
    letter = Image.alpha_composite(letter, hl)
    letter = Image.alpha_composite(letter, dk)
    # трещины по букве
    cr = Image.new("L", (N, N), 0)
    dc = ImageDraw.Draw(cr)
    for _ in range(9):
        x, y = rnd.uniform(300, 720), rnd.uniform(220, 800)
        for _ in range(rnd.randint(3, 6)):
            nx, ny = x + rnd.uniform(-38, 38), y + rnd.uniform(-38, 38)
            dc.line((x, y, nx, ny), fill=255, width=3)
            x, y = nx, ny
    crack = Image.new("RGBA", (N, N), (70, 40, 15, 0))
    crack.putalpha(ImageChops.multiply(cr, m).point(lambda v: int(v * 0.7)))
    letter = Image.alpha_composite(letter, crack)
    img = Image.alpha_composite(img, letter)

    # медальон: скруглённая форма с бронзовой рамкой и рунами
    frame = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    df = ImageDraw.Draw(frame)
    pad = 22
    df.rounded_rectangle((pad, pad, N - pad, N - pad), radius=200, outline=(150, 108, 52, 255), width=26)
    df.rounded_rectangle((pad + 30, pad + 30, N - pad - 30, N - pad - 30), radius=172, outline=(222, 178, 96, 255), width=6)
    df.rounded_rectangle((pad + 6, pad + 6, N - pad - 6, N - pad - 6), radius=196, outline=(236, 196, 120, 255), width=4)
    # руны-засечки по рамке
    for k in range(4):
        for j in range(5):
            t = 0.3 + j * 0.1
            x = pad + 13 + (N - 2 * pad - 26) * t
            for (a, b) in [((x, pad + 4), (x, pad + 22)), ((x, N - pad - 22), (x, N - pad - 4))] if k < 2 else [((pad + 4, x), (pad + 22, x)), ((N - pad - 22, x), (N - pad - 4, x))]:
                df.line((a, b), fill=(90, 60, 28, 255), width=5)
    img = Image.alpha_composite(img, frame)
    # обрезка по скруглённому квадрату (прозрачные углы)
    mask = Image.new("L", (N, N), 0)
    ImageDraw.Draw(mask).rounded_rectangle((pad, pad, N - pad, N - pad), radius=200, fill=255)
    out = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)

    out.resize((512, 512), Image.LANCZOS).save(os.path.join(ROOT, "icon.png"))
    out.save(os.path.join(ROOT, "icon.ico"), sizes=[(256, 256), (128, 128), (64, 64), (48, 48), (32, 32), (24, 24), (16, 16)])
    out.resize((1024, 1024)).save(os.path.join(ROOT, "previews", "icon_1024.png"))
    print("icon ok")


main()
