"""Картинки для README: окна приложения на подложке, а не голые скриншоты.

Запуск из корня репо:  python3 tool/brand/make_showcase.py

Берёт screenshots/*.png и пишет screenshots/showcase/*.png. После пересъёмки
скриншотов перегенерировать.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SHOTS = ROOT / "screenshots"
OUT = SHOTS / "showcase"

TONE = (21, 67, 67)  # цвет обложки на скриншотах
DARK = (17, 19, 20)
PAGE = (48, 52, 58)  # surface2: тёмные окна на нём не сливаются с фоном
LIGHT = (229, 233, 236)
PLUM = (45, 32, 66)  # обложка светлого окна на картинке с текстами


def window(name, width):
    """Скриншот шириной width со скруглёнными углами окна macOS."""
    shot = Image.open(SHOTS / f"{name}.png").convert("RGBA")
    shot = shot.resize((width, round(shot.height * width / shot.width)), Image.LANCZOS)
    mask = Image.new("L", shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, shot.width - 1, shot.height - 1), radius=round(width * 0.0085), fill=255
    )
    shot.putalpha(mask)
    return shot


def place(canvas, shot, at, shade=150):
    """Кладёт окно на подложку с мягкой тенью под ним."""
    x, y = at
    drop = round(shot.width * 0.02)
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (x, y + drop, x + shot.width, y + shot.height + drop),
        radius=round(shot.width * 0.0085),
        fill=(0, 0, 0, shade),
    )
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(drop * 1.6)))
    canvas.alpha_composite(shot, at)


def backdrop(size, colour):
    return Image.new("RGBA", size, colour + (255,))


def hero():
    """Светлое окно позади, тёмное впереди, за ними лента «Моей волны»."""
    canvas = backdrop((2400, 1500), TONE)
    ribbon = Image.open(SHOTS / "my-wave.png").convert("RGBA")
    ribbon = ribbon.crop((512, 300, 2880, 1340)).resize((3000, 1318), Image.LANCZOS)
    ribbon.putalpha(110)
    canvas.alpha_composite(ribbon, (-300, 160))
    place(canvas, window("light", 1500), (120, 110), shade=110)
    place(canvas, window("track-page", 1640), (640, 350))
    return canvas


def single(name, colour, shade=150):
    canvas = backdrop((2400, 1500), colour)
    place(canvas, window(name, 2040), (180, 105), shade)
    return canvas


def lyrics():
    """Два трека, две обложки: страница текста берёт цвет каждой."""
    canvas = backdrop((2400, 1500), PLUM)
    place(canvas, window("lyrics-light", 1560), (90, 90), shade=110)
    place(canvas, window("lyrics", 1560), (750, 435))
    return canvas


def tour():
    """Четыре экрана сеткой."""
    width, gap, edge = 1100, 60, 70
    shots = [window(n, width) for n in ("library", "queue", "stats", "light")]
    height = shots[0].height
    canvas = backdrop((edge * 2 + width * 2 + gap, edge * 2 + height * 2 + gap), PAGE)
    for i, shot in enumerate(shots):
        at = (edge + (i % 2) * (width + gap), edge + (i // 2) * (height + gap))
        place(canvas, shot, at, shade=120)
    return canvas


def main():
    OUT.mkdir(exist_ok=True)
    outputs = {
        "hero.png": hero(),
        "my-wave.png": single("my-wave", DARK),
        "lyrics.png": lyrics(),
        "palette.png": single("omnibox", LIGHT, shade=90),
        "tour.png": tour(),
    }
    for name, image in outputs.items():
        image.convert("RGB").save(OUT / name, optimize=True)
        print(name, image.size)


if __name__ == "__main__":
    main()
