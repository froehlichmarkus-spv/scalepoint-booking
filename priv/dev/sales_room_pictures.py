"""Generated pictures for the sales-room demo. No people, logos or customers."""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

INK = (23, 35, 51, 255)
TEAL = (62, 138, 128, 255)
SAND = (246, 241, 232, 255)
PAPER = (255, 252, 247, 255)
MIST = (214, 206, 194, 255)


def font(size):
    for path in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
    ):
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def base(w, h, colour=SAND):
    image = Image.new("RGBA", (w, h), colour)
    return image, ImageDraw.Draw(image)


def save(image, path):
    image.convert("RGB").save(path, "PNG")


def hero(path):
    image, draw = base(1600, 1000)
    wash = Image.new("RGBA", image.size, (0, 0, 0, 0))
    overlay = ImageDraw.Draw(wash)
    overlay.ellipse((980, -220, 1860, 660), fill=(62, 138, 128, 210))
    overlay.ellipse((-180, 560, 780, 1400), fill=(23, 35, 51, 36))
    overlay.ellipse((120, 70, 620, 570), fill=(255, 252, 247, 150))
    wash = wash.filter(ImageFilter.GaussianBlur(18))
    image = Image.alpha_composite(image, wash)
    draw = ImageDraw.Draw(image)
    draw.arc((160, 160, 1440, 920), start=206, end=334, fill=INK, width=10)
    for x in range(96, 640, 36):
        for y in range(96, 420, 36):
            draw.ellipse((x, y, x + 5, y + 5), fill=(23, 35, 51, 70))
    draw.rounded_rectangle((96, 720, 420, 784), radius=32, fill=TEAL)
    draw.rounded_rectangle((444, 748, 760, 784), radius=18, fill=(23, 35, 51, 230))
    save(image, path)


def quarter(path):
    image, draw = base(1200, 800, PAPER)
    title = font(42)
    label = font(28)
    draw.text((72, 64), "A quarter, in four moves", font=title, fill=INK)
    phases = [("01", 220), ("02", 340), ("03", 480), ("04", 300)]
    for index, (name, height) in enumerate(phases):
        x = 120 + index * 260
        top = 680 - height
        draw.rounded_rectangle((x, top, x + 140, 680), radius=70, fill=TEAL if index % 2 == 0 else INK)
        draw.text((x + 42, 710), name, font=label, fill=INK)
    save(image, path)


def offer(path):
    image, draw = base(1200, 800)
    title = font(42)
    body = font(28)
    draw.rounded_rectangle((80, 80, 1120, 720), radius=36, fill=PAPER)
    draw.text((140, 150), "The offer", font=title, fill=INK)
    lines = [
        "Who it is for",
        "What they buy",
        "Why it is this, and not the next idea",
    ]
    for index, line in enumerate(lines):
        y = 280 + index * 110
        draw.ellipse((150, y, 198, y + 48), fill=TEAL)
        draw.text((230, y + 6), line, font=body, fill=INK)
    save(image, path)


def week(path):
    image, draw = base(1200, 800, PAPER)
    title = font(42)
    label = font(26)
    draw.text((72, 64), "Where the week goes", font=title, fill=INK)
    days = [("Mon", 0.42), ("Tue", 0.68), ("Wed", 0.5), ("Thu", 0.86), ("Fri", 0.36)]
    for index, (name, share) in enumerate(days):
        x = 110 + index * 210
        height = int(420 * share)
        top = 620 - height
        colour = TEAL if index % 2 == 0 else INK
        draw.rounded_rectangle((x, top, x + 120, 620), radius=60, fill=colour)
        draw.text((x + 28, 650), name, font=label, fill=INK)
    save(image, path)


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    hero(out / "hero.png")
    quarter(out / "quarter.png")
    offer(out / "offer.png")
    week(out / "week.png")
