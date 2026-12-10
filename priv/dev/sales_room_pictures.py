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

WIDTH = 1200
HEIGHT = 750
MARGIN = 64
TITLE = 80
LABEL = 44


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


def fit_title(draw, title):
    size = TITLE
    limit = WIDTH - 2 * MARGIN
    while size > 46 and draw.textlength(title, font=font(size)) > limit:
        size -= 2
    return font(size)


def quarter(path, title):
    image, draw = base(PAPER)
    draw.text((MARGIN, 48), title, font=fit_title(draw, title), fill=INK)
    phases = [("01", 220), ("02", 320), ("03", 420), ("04", 280)]
    bar = 120
    gap = (WIDTH - 2 * MARGIN - 4 * bar) // 3
    floor = HEIGHT - 96
    for index, (name, height) in enumerate(phases):
        x = MARGIN + index * (bar + gap)
        top = floor - height
        colour = TEAL if index % 2 == 0 else INK
        draw.rounded_rectangle((x, top, x + bar, floor), radius=60, fill=colour)
        draw.text((x + 28, floor + 16), name, font=font(LABEL), fill=INK)
    save(image, path)


def wrapped(draw, text, body, limit):
    words = text.split()
    lines = []
    current = ""
    for word in words:
        trial = word if current == "" else f"{current} {word}"
        if draw.textlength(trial, font=body) <= limit:
            current = trial
        else:
            if current:
                lines.append(current)
            current = word
    if current:
        lines.append(current)
    return lines or [text]


def offer(path, title, lines):
    image, draw = base(SAND)
    inset = 36
    draw.rounded_rectangle((inset, inset, WIDTH - inset, HEIGHT - inset), radius=36, fill=PAPER)
    draw.text((inset + 48, inset + 28), title, font=fit_title(draw, title), fill=INK)
    # As large as the week picture's lettering, and still inside the card.
    body_size = 64
    rows = []
    while body_size >= LABEL:
        body = font(body_size)
        limit = WIDTH - inset * 2 - 170
        rows = [wrapped(draw, line, body, limit) for line in lines]
        y = 188
        for parts in rows:
            y += len(parts) * (body_size + 8) + 36
        if y <= HEIGHT - inset:
            break
        body_size -= 2
    body = font(body_size)
    content = sum(len(parts) * (body_size + 8) for parts in rows)
    spare = max(0, (HEIGHT - inset - 20) - 188 - content)
    gap = spare / max(len(rows), 1)
    y = 188
    for parts in rows:
        draw.ellipse((inset + 48, y + 6, inset + 100, y + 58), fill=TEAL)
        for part_index, part in enumerate(parts):
            draw.text((inset + 120, y + part_index * (body_size + 8)), part, font=body, fill=INK)
        y += len(parts) * (body_size + 8) + gap
    save(image, path)


def week(path, title, days):
    image, draw = base(PAPER)
    draw.text((MARGIN, 48), title, font=fit_title(draw, title), fill=INK)
    count = len(days)
    bar = 120
    gap = (WIDTH - 2 * MARGIN - count * bar) // (count - 1)
    floor = HEIGHT - 96
    for index, (name, share) in enumerate(days):
        x = MARGIN + index * (bar + gap)
        height = int(380 * share)
        top = floor - height
        colour = TEAL if index % 2 == 0 else INK
        draw.rounded_rectangle((x, top, x + bar, floor), radius=60, fill=colour)
        draw.text((x + 28, floor + 16), name, font=font(LABEL), fill=INK)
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
