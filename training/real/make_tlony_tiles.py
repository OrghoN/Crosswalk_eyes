"""Cut Traffic Lights of New York (TLoNY) photos into 640x640 training tiles.

TLoNY (MIT, https://huggingface.co/datasets/mehmetkeremturkcan/traffic-lights-of-new-york)
has large street photos where pedestrian signals are often only 10 to 40
pixels tall. The app looks at zoomed crops, so we cut square tiles around
each signal at random scales, so the signal ends up 10 to 120 pixels tall in
the 640 input, plus some tiles with no pedestrian signal.

Classes are mapped to ours: pedred (5) -> 0 don't walk, pedgreen (6) -> 1
walk. Vehicle lights and pedunknown are dropped, so they act as background.

The train and val photos are the ones listed in TLoNY's train.txt and val.txt.

Usage: python make_tlony_tiles.py TLONY_DIR OUT_DIR --per-signal 6 --seed 1
"""

import argparse
import math
import random
from pathlib import Path

from PIL import Image

MAP = {"5": 0, "6": 1}
SIZE = 640


def read_boxes(label_path, W, H):
    boxes = []
    for line in label_path.read_text().splitlines():
        p = line.split()
        if len(p) < 5:
            continue
        cx, cy, w, h = (float(v) for v in p[1:5])
        boxes.append((p[0], (cx - w / 2) * W, (cy - h / 2) * H, (cx + w / 2) * W, (cy + h / 2) * H))
    return boxes


def tile_labels(boxes, x0, y0, S):
    out = []
    for cls, x1, y1, x2, y2 in boxes:
        if cls not in MAP:
            continue
        ix1, iy1, ix2, iy2 = max(x1, x0), max(y1, y0), min(x2, x0 + S), min(y2, y0 + S)
        if ix2 <= ix1 or iy2 <= iy1:
            continue
        if (ix2 - ix1) * (iy2 - iy1) < 0.6 * (x2 - x1) * (y2 - y1):
            continue
        k = SIZE / S
        cx, cy = ((ix1 + ix2) / 2 - x0) * k, ((iy1 + iy2) / 2 - y0) * k
        w, h = (ix2 - ix1) * k, (iy2 - iy1) * k
        if h < 4:
            continue
        out.append(f"{MAP[cls]} {cx / SIZE:.6f} {cy / SIZE:.6f} {w / SIZE:.6f} {h / SIZE:.6f}")
    return out


def ped_overlaps(boxes, x0, y0, S):
    """True if the tile cuts into a pedestrian signal without keeping it."""
    for cls, x1, y1, x2, y2 in boxes:
        if cls not in ("5", "6", "7"):
            continue
        if x2 > x0 and x1 < x0 + S and y2 > y0 and y1 < y0 + S:
            return True
    return False


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("tlony", type=Path)
    ap.add_argument("out", type=Path)
    ap.add_argument("--per-signal", type=int, default=6)
    ap.add_argument("--negatives", type=float, default=0.3, help="negative tiles per positive tile")
    ap.add_argument("--min-h", type=float, default=10)
    ap.add_argument("--max-h", type=float, default=120)
    ap.add_argument("--seed", type=int, default=1)
    args = ap.parse_args()
    rng = random.Random(args.seed)
    counts = {}
    for split in ("train", "val"):
        (args.out / "images" / split).mkdir(parents=True, exist_ok=True)
        (args.out / "labels" / split).mkdir(parents=True, exist_ok=True)
        n_pos = n_neg = 0
        listed = [ln.strip() for ln in (args.tlony / f"{split}.txt").read_text().splitlines() if ln.strip()]
        for rel in sorted(listed):
            img_path = args.tlony / rel
            lab = img_path.parent.parent.parent / "labels" / img_path.parent.name / (img_path.stem + ".txt")
            if not lab.exists():
                continue
            im = Image.open(img_path).convert("RGB")
            W, H = im.size
            boxes = read_boxes(lab, W, H)
            peds = [b for b in boxes if b[0] in MAP]
            tiles = []
            for b in peds:
                h = b[4] - b[2]
                for _ in range(args.per_signal):
                    target = math.exp(rng.uniform(math.log(args.min_h), math.log(args.max_h)))
                    S = h * SIZE / target
                    S = max(min(S, min(W, H)), 256, (b[3] - b[1]) * 1.2, h * 1.2)
                    if S > min(W, H):
                        continue
                    x0 = rng.uniform(max(0, b[3] - S), min(W - S, b[1]))
                    y0 = rng.uniform(max(0, b[4] - S), min(H - S, b[2]))
                    tiles.append((x0, y0, S))
            n_neg_want = int(round(len(tiles) * args.negatives))
            tries = 0
            while n_neg_want > 0 and tries < 50 * n_neg_want:
                tries += 1
                S = rng.uniform(256, min(W, H))
                x0, y0 = rng.uniform(0, W - S), rng.uniform(0, H - S)
                if ped_overlaps(boxes, x0, y0, S):
                    continue
                tiles.append((x0, y0, S))
                n_neg_want -= 1
            for i, (x0, y0, S) in enumerate(tiles):
                S = min(S, W, H)
                x0 = min(max(0.0, x0), W - S)
                y0 = min(max(0.0, y0), H - S)
                labels = tile_labels(boxes, x0, y0, S)
                if not labels and ped_overlaps(boxes, x0, y0, S):
                    continue  # signal cut in half: skip rather than mislabel
                crop = im.resize((SIZE, SIZE), Image.BILINEAR, box=(x0, y0, x0 + S, y0 + S))
                name = f"{img_path.stem}_{i:03d}"
                crop.save(args.out / "images" / split / f"{name}.jpg", quality=92)
                (args.out / "labels" / split / f"{name}.txt").write_text("\n".join(labels) + ("\n" if labels else ""))
                if labels:
                    n_pos += 1
                else:
                    n_neg += 1
        counts[split] = (n_pos, n_neg)
    (args.out / "data.yaml").write_text(
        f"path: {args.out.resolve()}\ntrain: images/train\nval: images/val\nnames:\n  0: ped_light_stop\n  1: ped_light_go\n"
    )
    print("tiles with signals / without:", counts)


if __name__ == "__main__":
    main()
