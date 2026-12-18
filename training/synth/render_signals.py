"""Draws US pedestrian signal faces for synthetic training data.

The shapes follow the MUTCD pedestrian signal (section 4E): a Portland
orange raised hand for DON'T WALK, a lunar white walking person for WALK,
and an optional orange countdown. Each face comes in a few common layouts:

- one section with the hand and the person side by side
- one section with both symbols overlaid in the same spot
- two sections stacked, hand on top
- a countdown unit: overlaid symbols on the left, two digits on the right

Every call returns an RGBA image of the whole signal head and the box of the
lit symbol (the label), in that image's pixel coordinates.
"""

from __future__ import annotations

import math
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ORANGE = [(255, 110, 20), (255, 130, 40), (250, 95, 10), (255, 150, 60)]
WHITE = [(245, 245, 255), (235, 240, 250), (255, 255, 245), (225, 235, 255)]
HOUSINGS = [(18, 18, 18), (25, 25, 25), (10, 10, 12), (30, 38, 30),
            (200, 160, 20), (40, 40, 40)]

DONT_WALK, WALK, DARK = 0, 1, 2


# --- symbol masks, drawn in a 100 x 120 box -------------------------------

def _hand_mask(rng: random.Random) -> Image.Image:
    m = Image.new('L', (100, 120), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle((22, 52, 80, 112), radius=14, fill=255)  # palm
    fingers = [(24, 14, 36, 62), (38, 6, 50, 60), (52, 8, 64, 60), (66, 18, 78, 62)]
    for f in fingers:
        d.rounded_rectangle(f, radius=6, fill=255)
    # thumb, sticking out to one side
    pts = [(80, 70), (96, 50), (99, 58), (84, 84)]
    d.polygon(pts, fill=255)
    if rng.random() < 0.5:
        m = m.transpose(Image.FLIP_LEFT_RIGHT)
    return m


def _person_mask(rng: random.Random) -> Image.Image:
    m = Image.new('L', (100, 120), 0)
    d = ImageDraw.Draw(m)
    w = 11
    d.ellipse((42, 2, 60, 20), fill=255)  # head
    hip, neck = (48, 66), (52, 26)
    d.line([neck, hip], fill=255, width=w + 3)  # body
    d.line([(52, 30), (34, 52), (28, 70)], fill=255, width=w, joint='curve')  # back arm
    d.line([(52, 30), (68, 50), (78, 64)], fill=255, width=w, joint='curve')  # front arm
    d.line([hip, (34, 92), (22, 116)], fill=255, width=w, joint='curve')  # back leg
    d.line([hip, (64, 92), (72, 116)], fill=255, width=w, joint='curve')  # front leg
    if rng.random() < 0.5:
        m = m.transpose(Image.FLIP_LEFT_RIGHT)
    return m


_SEGMENTS = {
    '0': 'abcdef', '1': 'bc', '2': 'abged', '3': 'abgcd', '4': 'fgbc',
    '5': 'afgcd', '6': 'afgedc', '7': 'abc', '8': 'abcdefg', '9': 'abcdfg',
}


def _digit_mask(ch: str) -> Image.Image:
    m = Image.new('L', (50, 100), 0)
    d = ImageDraw.Draw(m)
    t = 9
    seg = {
        'a': (8, 2, 42, 2 + t), 'g': (8, 46, 42, 46 + t), 'd': (8, 89, 42, 89 + t),
        'f': (4, 6, 4 + t, 50), 'b': (37, 6, 37 + t, 50),
        'e': (4, 50, 4 + t, 94), 'c': (37, 50, 37 + t, 94),
    }
    for s in _SEGMENTS[ch]:
        d.rectangle(seg[s], fill=255)
    return m


def _led(mask: Image.Image, rng: random.Random, pitch: int) -> Image.Image:
    """Turns a solid mask into a grid of LED dots, as most US signals look."""
    w, h = mask.size
    out = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(out)
    r = max(1, pitch * rng.uniform(0.3, 0.45))
    px = mask.load()
    for y in range(pitch // 2, h, pitch):
        for x in range(pitch // 2, w, pitch):
            if px[x, y] > 128:
                d.ellipse((x - r, y - r, x + r, y + r), fill=255)
    return out


def _symbol_layer(mask: Image.Image, color, rng: random.Random, lit: bool,
                  style: str) -> Image.Image:
    """Colour a mask. Lit symbols glow; dark ones are faint grey."""
    if style == 'led':
        mask = _led(mask, rng, pitch=rng.choice([6, 7, 8, 9]))
    elif style == 'outline':
        inner = mask.filter(ImageFilter.MinFilter(9))
        mask = ImageChops.subtract(mask, inner)
    if lit:
        layer = Image.new('RGBA', mask.size, color + (0,))
        layer.putalpha(mask)
        glow = mask.filter(ImageFilter.GaussianBlur(rng.uniform(2, 6)))
        glow = glow.point(lambda v: int(v * rng.uniform(0.4, 0.8)))
        g = Image.new('RGBA', mask.size, color + (0,))
        g.putalpha(glow)
        return Image.alpha_composite(g, layer)
    # unlit: faint grey, sometimes invisible
    grey = rng.randint(30, 70)
    layer = Image.new('RGBA', mask.size, (grey, grey, grey, 0))
    layer.putalpha(mask.point(lambda v: int(v * rng.uniform(0.0, 0.6))))
    return layer


def render(state: int, rng: random.Random):
    """Returns (rgba_image, label_box or None) for one signal head.

    state is DONT_WALK, WALK or DARK (the off half of a flash: nothing lit).
    """
    layout = rng.choices(['side', 'overlay', 'stack', 'countdown'],
                         weights=[3, 2, 2, 3])[0]
    style = rng.choices(['led', 'solid', 'outline'], weights=[6, 3, 1])[0]
    housing = rng.choice(HOUSINGS)
    face_col = tuple(max(0, c // 6) for c in housing) if housing[0] > 100 else (
        rng.randint(5, 22),) * 3
    orange, white = rng.choice(ORANGE), rng.choice(WHITE)
    hand_lit, walk_lit = state == DONT_WALK, state == WALK

    S = 2  # draw at 2x then shrink, for smooth edges
    hand = _hand_mask(rng)
    person = _person_mask(rng)

    if layout == 'side':
        W, H = 260, 150
        slots = {'hand': (20, 15), 'person': (140, 15)}
    elif layout == 'overlay':
        W, H = 150, 150
        slots = {'hand': (25, 15), 'person': (25, 15)}
    elif layout == 'stack':
        W, H = 140, 290
        slots = {'hand': (20, 15), 'person': (20, 160)}
    else:  # countdown
        W, H = 270, 150
        slots = {'hand': (20, 15), 'person': (20, 15)}

    border = rng.randint(8, 18)
    img = Image.new('RGBA', ((W + 2 * border) * S, (H + 2 * border) * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((0, 0, img.width - 1, img.height - 1), radius=8 * S,
                        fill=housing + (255,))
    d.rectangle((border * S, border * S, (border + W) * S, (border + H) * S),
                fill=face_col + (255,))

    box = None
    symbols = [('hand', hand, orange, hand_lit), ('person', person, white, walk_lit)]
    symbols.sort(key=lambda s: s[3])  # unlit first, so a lit symbol is on top
    for name, mask, color, lit in symbols:
        layer = _symbol_layer(mask, color, rng, lit, style)
        layer = layer.resize((layer.width * S, layer.height * S), Image.LANCZOS)
        x, y = slots[name]
        ox, oy = (border + x) * S, (border + y) * S
        img.alpha_composite(layer, (ox, oy))
        if lit:
            bb = mask.getbbox()
            box = (ox + bb[0] * S, oy + bb[1] * S, ox + bb[2] * S, oy + bb[3] * S)

    if layout == 'countdown' and rng.random() < 0.8 and state != DARK:
        n = rng.randint(1, 25) if hand_lit or walk_lit else rng.randint(1, 9)
        text = f'{n:2d}'
        for i, ch in enumerate(text):
            if ch == ' ':
                continue
            dm = _digit_mask(ch)
            if style == 'led':
                dm = _led(dm, rng, pitch=6)
            col = rng.choice(ORANGE)
            lay = Image.new('RGBA', dm.size, col + (0,))
            lay.putalpha(dm)
            lay = lay.resize((int(dm.width * 1.1 * S), int(dm.height * 1.1 * S)))
            img.alpha_composite(lay, ((border + 145 + i * 60) * S, (border + 20) * S))

    # shrink to normal scale
    img = img.resize((img.width // S, img.height // S), Image.LANCZOS)
    if box:
        box = tuple(v / S for v in box)
    return img, box


def vehicle_light(rng: random.Random) -> Image.Image:
    """A three-section traffic signal for cars: an unlabelled distractor."""
    w, h = 60, 170
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    housing = rng.choice([(20, 20, 20), (200, 160, 20), (30, 40, 30)])
    d.rounded_rectangle((0, 0, w - 1, h - 1), radius=8, fill=housing + (255,))
    lit = rng.randrange(3)
    cols = [(255, 40, 30), (255, 190, 20), (40, 255, 140)]
    for i in range(3):
        cy = 30 + i * 55
        c = cols[i] if i == lit else (40, 40, 40)
        if i == lit and rng.random() < 0.2:
            # arrow instead of a ball
            d.polygon([(14, cy), (34, cy - 16), (34, cy - 6), (48, cy - 6),
                       (48, cy + 6), (34, cy + 6), (34, cy + 16)], fill=c + (255,))
        else:
            d.ellipse((10, cy - 20, 50, cy + 20), fill=c + (255,))
    if rng.random() < 0.5:
        img = img.filter(ImageFilter.GaussianBlur(0.8))
    return img


def other_distractor(rng: random.Random) -> Image.Image:
    """Bright orange or white things that are not pedestrian signals."""
    kind = rng.choice(['lamp', 'brake', 'sign', 'window'])
    if kind == 'lamp':
        r = rng.randint(6, 20)
        img = Image.new('RGBA', (r * 4, r * 4), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        col = rng.choice([(255, 170, 60), (255, 230, 190), (250, 250, 255)])
        d.ellipse((r, r, 3 * r, 3 * r), fill=col + (255,))
        return img.filter(ImageFilter.GaussianBlur(r / 3))
    if kind == 'brake':
        img = Image.new('RGBA', (80, 24), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((0, 0, 79, 23), radius=6, fill=(230, 30, 20, 255))
        return img.filter(ImageFilter.GaussianBlur(1.5))
    if kind == 'sign':
        img = Image.new('RGBA', (90, 90), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        col = rng.choice([(250, 140, 20), (240, 240, 240), (220, 30, 30)])
        if rng.random() < 0.5:
            d.regular_polygon((45, 45, 44), 4, rotation=45, fill=col + (255,))
        else:
            d.rectangle((5, 15, 85, 75), fill=col + (255,))
        return img
    img = Image.new('RGBA', (60, 80), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 59, 79), fill=(255, 200, 120, 255))
    return img.filter(ImageFilter.GaussianBlur(1))


def tilt(img: Image.Image, box, rng: random.Random):
    """Small rotation and squash, to look like a signal seen at an angle."""
    angle = rng.uniform(-8, 8)
    sx = rng.uniform(0.75, 1.0)
    w, h = img.size
    img = img.resize((max(1, int(w * sx)), h), Image.LANCZOS)
    if box:
        box = (box[0] * sx, box[1], box[2] * sx, box[3])
    cx, cy = img.width / 2, img.height / 2
    rot = img.rotate(angle, resample=Image.BICUBIC, expand=True)
    if box:
        dx, dy = (rot.width - img.width) / 2, (rot.height - img.height) / 2
        a = math.radians(-angle)
        pts = [(box[0], box[1]), (box[2], box[1]), (box[0], box[3]), (box[2], box[3])]
        moved = []
        for x, y in pts:
            x0, y0 = x - cx, y - cy
            moved.append((x0 * math.cos(a) - y0 * math.sin(a) + cx + dx,
                          x0 * math.sin(a) + y0 * math.cos(a) + cy + dy))
        xs, ys = [p[0] for p in moved], [p[1] for p in moved]
        box = (min(xs), min(ys), max(xs), max(ys))
    return rot, box
