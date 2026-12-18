"""Builds a synthetic YOLO dataset of US pedestrian signals on real photos.

Signal faces come from render_signals.py. Backgrounds are ordinary photos
(we used Pascal VOC 2007: trainval for training, test for validation, so the
two never share a background). Most signals are drawn small, the way a
signal looks from across a street, because the starting model only saw
close-ups.

Usage:
  python -I make_dataset.py --bg-train DIR --bg-val DIR --out DIR \
      [--train 4000] [--val 600] [--seed 0]

Labels: class 0 = DON'T WALK (lit hand), class 1 = WALK (lit person).
"""

from __future__ import annotations

import argparse
import io
import math
import os
import random
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_signals as R  # noqa: E402


def log_uniform(rng, lo, hi):
    return math.exp(rng.uniform(math.log(lo), math.log(hi)))


def background(rng, paths):
    img = Image.open(rng.choice(paths)).convert('RGB')
    portrait = rng.random() < 0.6  # phones are usually held upright
    tw, th = (480, 640) if portrait else (640, 480)
    # random crop with the target aspect, then resize
    scale = max(tw / img.width, th / img.height) * rng.uniform(1.0, 1.6)
    img = img.resize((max(tw, int(img.width * scale)), max(th, int(img.height * scale))),
                     Image.BILINEAR)
    x = rng.randint(0, img.width - tw)
    y = rng.randint(0, img.height - th)
    img = img.crop((x, y, x + tw, y + th))
    # light: day, overcast, dusk, night
    mood = rng.choices(['day', 'dull', 'dusk', 'night'], weights=[4, 2, 2, 2])[0]
    if mood == 'dull':
        img = ImageEnhance.Contrast(img).enhance(rng.uniform(0.6, 0.9))
    elif mood == 'dusk':
        img = ImageEnhance.Brightness(img).enhance(rng.uniform(0.35, 0.6))
    elif mood == 'night':
        img = ImageEnhance.Brightness(img).enhance(rng.uniform(0.1, 0.3))
    return img, mood


def place(rng, canvas, sprite, taken, cx_range=(0.1, 0.9), cy_range=(0.1, 0.7)):
    """Pick a spot for a sprite that does not overlap earlier ones."""
    W, H = canvas.size
    for _ in range(20):
        x = int(rng.uniform(*cx_range) * W - sprite.width / 2)
        y = int(rng.uniform(*cy_range) * H - sprite.height / 2)
        x = min(max(x, -sprite.width // 4), W - sprite.width * 3 // 4)
        y = min(max(y, -sprite.height // 4), H - sprite.height * 3 // 4)
        r = (x, y, x + sprite.width, y + sprite.height)
        if all(r[2] < t[0] or r[0] > t[2] or r[3] < t[1] or r[1] > t[3] for t in taken):
            taken.append(r)
            return x, y
    return None


def add_pole(rng, sprite):
    """Sometimes give the head a pole or bracket, as on a real street."""
    if rng.random() < 0.5:
        return sprite, 0, 0
    w, h = sprite.size
    pole_w = max(2, int(w * rng.uniform(0.08, 0.15)))
    below = rng.random() < 0.7
    extra = int(h * rng.uniform(0.5, 1.5))
    out = Image.new('RGBA', (w, h + extra), (0, 0, 0, 0))
    col = rng.choice([(70, 70, 70), (40, 40, 40), (120, 120, 115), (160, 130, 30)])
    d = ImageDraw.Draw(out)
    px = w // 2 - pole_w // 2 + rng.randint(-w // 4, w // 4)
    if below:
        d.rectangle((px, h - 2, px + pole_w, h + extra), fill=col + (255,))
        out.alpha_composite(sprite, (0, 0))
        return out, 0, 0
    d.rectangle((px, 0, px + pole_w, extra + 2), fill=col + (255,))
    out.alpha_composite(sprite, (0, extra))
    return out, 0, extra


def signal_sprite(rng, state, mood):
    sprite, box = R.render(state, rng)
    sprite, box = R.tilt(sprite, box, rng)
    # Target height of the lit symbol in final pixels. Mostly small.
    if rng.random() < 0.7:
        sym_h = log_uniform(rng, 7, 60)
    else:
        sym_h = log_uniform(rng, 60, 220)
    ref = (box[3] - box[1]) if box else 100.0
    k = sym_h / ref
    new = (max(3, int(sprite.width * k)), max(3, int(sprite.height * k)))
    sprite = sprite.resize(new, Image.LANCZOS)
    if box:
        box = tuple(v * k for v in box)
    # how the camera sees it: blur, exposure
    if rng.random() < 0.6:
        sprite = sprite.filter(ImageFilter.GaussianBlur(rng.uniform(0.3, 1.2)))
    gain = rng.uniform(0.75, 1.5) if mood in ('day', 'dull') else rng.uniform(1.0, 1.8)
    rgb = sprite.convert('RGB')
    rgb = ImageEnhance.Brightness(rgb).enhance(gain)
    rgb.putalpha(sprite.getchannel('A'))
    sprite = rgb
    sprite, dx, dy = add_pole(rng, sprite)
    if box:
        box = (box[0] + dx, box[1] + dy, box[2] + dx, box[3] + dy)
    return sprite, box


def finish(rng, img):
    """Camera noise and compression over the whole frame."""
    arr = np.asarray(img).astype(np.float32)
    if rng.random() < 0.7:
        arr += np.random.default_rng(rng.randrange(1 << 30)).normal(
            0, rng.uniform(1, 7), arr.shape)
    if rng.random() < 0.3:  # colour cast
        arr *= np.array([rng.uniform(0.9, 1.1) for _ in range(3)])
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    if rng.random() < 0.15:
        img = img.filter(ImageFilter.BoxBlur(rng.uniform(0.5, 1.5)))
    buf = io.BytesIO()
    img.save(buf, 'JPEG', quality=rng.randint(45, 95))
    return Image.open(io.BytesIO(buf.getvalue())).convert('RGB')


def make_one(args):
    idx, seed, bg_paths, out_img, out_lbl = args
    rng = random.Random(seed * 1_000_003 + idx)
    img, mood = background(rng, bg_paths)
    canvas = img.convert('RGBA')
    W, H = canvas.size
    taken, labels = [], []

    n = rng.choices([0, 1, 2, 3], weights=[15, 55, 25, 5])[0]
    for _ in range(n):
        state = rng.choices([R.DONT_WALK, R.WALK, R.DARK], weights=[45, 40, 15])[0]
        sprite, box = signal_sprite(rng, state, mood)
        pos = place(rng, canvas, sprite, taken)
        if pos is None:
            continue
        canvas.alpha_composite(sprite, (max(pos[0], 0), max(pos[1], 0)),
                               (max(-pos[0], 0), max(-pos[1], 0)))
        if box:
            x1, y1 = box[0] + pos[0], box[1] + pos[1]
            x2, y2 = box[2] + pos[0], box[3] + pos[1]
            x1, y1, x2, y2 = max(0, x1), max(0, y1), min(W, x2), min(H, y2)
            if x2 - x1 >= 3 and y2 - y1 >= 5:
                labels.append((state, (x1 + x2) / 2 / W, (y1 + y2) / 2 / H,
                               (x2 - x1) / W, (y2 - y1) / H))

    for _ in range(rng.choices([0, 1, 2, 3], weights=[35, 35, 20, 10])[0]):
        d = R.vehicle_light(rng) if rng.random() < 0.6 else R.other_distractor(rng)
        k = log_uniform(rng, 0.05, 0.6)
        d = d.resize((max(2, int(d.width * k)), max(3, int(d.height * k))), Image.LANCZOS)
        pos = place(rng, canvas, d, taken, cy_range=(0.05, 0.9))
        if pos:
            canvas.alpha_composite(d, (max(pos[0], 0), max(pos[1], 0)),
                                   (max(-pos[0], 0), max(-pos[1], 0)))

    final = finish(rng, canvas.convert('RGB'))
    name = f'syn_{seed}_{idx:05d}'
    final.save(os.path.join(out_img, name + '.jpg'), quality=92)
    with open(os.path.join(out_lbl, name + '.txt'), 'w') as f:
        for c, cx, cy, w, h in labels:
            f.write(f'{c} {cx:.6f} {cy:.6f} {w:.6f} {h:.6f}\n')
    return len(labels)


def build(split, n, bg_dir, out, seed):
    bg_paths = sorted(str(p) for p in Path(bg_dir).glob('*.jpg'))
    out_img = os.path.join(out, 'images', split)
    out_lbl = os.path.join(out, 'labels', split)
    os.makedirs(out_img, exist_ok=True)
    os.makedirs(out_lbl, exist_ok=True)
    jobs = [(i, seed, bg_paths, out_img, out_lbl) for i in range(n)]
    with Pool(os.cpu_count()) as pool:
        counts = pool.map(make_one, jobs, chunksize=20)
    print(split, n, 'images,', sum(counts), 'labelled signals')


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--bg-train', required=True)
    ap.add_argument('--bg-val', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--train', type=int, default=4000)
    ap.add_argument('--val', type=int, default=600)
    ap.add_argument('--seed', type=int, default=0)
    a = ap.parse_args()
    build('train', a.train, a.bg_train, a.out, a.seed)
    build('val', a.val, a.bg_val, a.out, a.seed + 1)
    with open(os.path.join(a.out, 'data.yaml'), 'w') as f:
        f.write(f'path: {os.path.abspath(a.out)}\ntrain: images/train\nval: images/val\n'
                "names:\n  0: ped_light_stop\n  1: ped_light_go\n")
