"""Generated pictures for the sales-room demo. No people, logos or customers.

Each language gets its own set, drawn at 16:10 with the title and the labels
inside a margin so a 16:10 frame does not cut them.
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

INK = (23, 35, 51, 255)
TEAL = (62, 138, 128, 255)
SAND = (246, 241, 232, 255)
PAPER = (255, 252, 247, 255)

WIDTH = 1600
HEIGHT = 1000
MARGIN = 96


def font(size):
    for path in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
    ):
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def base(colour=SAND):
    image = Image.new("RGBA", (WIDTH, HEIGHT), colour)
    return image, ImageDraw.Draw(image)


def save(image, path):
    image.convert("RGB").save(path, "PNG")


def quarter(path, title):
    image, draw = base(PAPER)
    draw.text((MARGIN, MARGIN), title, font=font(48), fill=INK)
    phases = [("01", 280), ("02", 420), ("03", 560), ("04", 360)]
    gap = (WIDTH - 2 * MARGIN - 4 * 160) // 3
    for index, (name, height) in enumerate(phases):
        x = MARGIN + index * (160 + gap)
        top = 820 - height
        colour = TEAL if index % 2 == 0 else INK
        draw.rounded_rectangle((x, top, x + 160, 820), radius=80, fill=colour)
        draw.text((x + 48, 848), name, font=font(32), fill=INK)
    save(image, path)


def offer(path, title, lines):
    image, draw = base(SAND)
    draw.rounded_rectangle((MARGIN, MARGIN, WIDTH - MARGIN, HEIGHT - MARGIN), radius=40, fill=PAPER)
    draw.text((MARGIN + 64, MARGIN + 56), title, font=font(48), fill=INK)
    for index, line in enumerate(lines):
        y = 360 + index * 140
        draw.ellipse((MARGIN + 72, y, MARGIN + 128, y + 56), fill=TEAL)
        draw.text((MARGIN + 168, y + 8), line, font=font(32), fill=INK)
    save(image, path)


def week(path, title, days):
    image, draw = base(PAPER)
    draw.text((MARGIN, MARGIN), title, font=font(48), fill=INK)
    count = len(days)
    bar = 140
    gap = (WIDTH - 2 * MARGIN - count * bar) // (count - 1)
    for index, (name, share) in enumerate(days):
        x = MARGIN + index * (bar + gap)
        height = int(460 * share)
        top = 800 - height
        colour = TEAL if index % 2 == 0 else INK
        draw.rounded_rectangle((x, top, x + bar, 800), radius=70, fill=colour)
        draw.text((x + 36, 836), name, font=font(32), fill=INK)
    save(image, path)


COPIES = {
    "en": {
        "quarter": "A quarter, in four moves",
        "offer_title": "The offer",
        "offer_lines": (
            "Who it is for",
            "What they buy",
            "Why it is this, and not the next idea",
        ),
        "week": "Where the week goes",
        "days": (("Mon", 0.42), ("Tue", 0.68), ("Wed", 0.5), ("Thu", 0.86), ("Fri", 0.36)),
    },
    "de": {
        "quarter": "Ein Quartal in vier Schritten",
        "offer_title": "Das Angebot",
        "offer_lines": (
            "Für wen es ist",
            "Was sie kaufen",
            "Warum genau das, und nicht die nächste Idee",
        ),
        "week": "Wohin die Woche geht",
        "days": (("Mo", 0.42), ("Di", 0.68), ("Mi", 0.5), ("Do", 0.86), ("Fr", 0.36)),
    },
}


def draw(out):
    out = Path(out)
    for locale, copy in COPIES.items():
        folder = out / locale
        folder.mkdir(parents=True, exist_ok=True)
        quarter(folder / "quarter.png", copy["quarter"])
        offer(folder / "offer.png", copy["offer_title"], copy["offer_lines"])
        week(folder / "week.png", copy["week"], copy["days"])


if __name__ == "__main__":
    draw(sys.argv[1])
