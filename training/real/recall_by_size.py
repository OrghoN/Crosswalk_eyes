"""Recall and false alarms on 640x640 tiles, split by signal height.

Usage: python recall_by_size.py MODEL.pt TILES_DIR [--conf 0.35]

A signal counts as found when a box of the right class overlaps it with
IoU >= 0.3 (signals are small, so box edges are uncertain by a few pixels).
"""

import argparse
import glob
import os

from ultralytics import YOLO

BINS = [(0, 20), (20, 40), (40, 80), (80, 1000)]


def iou(a, b):
    ix = max(0, min(a[2], b[2]) - max(a[0], b[0]))
    iy = max(0, min(a[3], b[3]) - max(a[1], b[1]))
    inter = ix * iy
    u = (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - inter
    return inter / u if u > 0 else 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("model")
    ap.add_argument("tiles")
    ap.add_argument("--conf", type=float, default=0.35)
    args = ap.parse_args()
    m = YOLO(args.model)
    found = {b: [0, 0] for b in BINS}
    wrong_class = 0
    hand_as_walk = 0
    false_alarms = 0
    neg_tiles = neg_tiles_with_alarm = 0
    for img in sorted(glob.glob(os.path.join(args.tiles, "images/val/*.jpg"))):
        lab = img.replace("/images/", "/labels/").replace(".jpg", ".txt")
        gts = []
        for line in open(lab):
            p = line.split()
            if not p:
                continue
            c, cx, cy, w, h = int(p[0]), *(float(v) * 640 for v in p[1:])
            gts.append((c, (cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2), h))
        r = m.predict(img, imgsz=640, conf=args.conf, verbose=False)[0]
        preds = [(int(b.cls), b.xyxy[0].tolist()) for b in r.boxes]
        used = set()
        for c, box, h in gts:
            b = next(bb for bb in BINS if bb[0] <= h < bb[1])
            found[b][1] += 1
            hit = None
            for i, (pc, pb) in enumerate(preds):
                if iou(box, pb) >= 0.3:
                    hit = i
                    if pc == c:
                        break
            if hit is not None:
                used.add(hit)
                if preds[hit][0] == c:
                    found[b][0] += 1
                else:
                    wrong_class += 1
                    if c == 0:
                        hand_as_walk += 1
        extra = len(preds) - len(used)
        false_alarms += extra
        if not gts:
            neg_tiles += 1
            neg_tiles_with_alarm += bool(preds)
    print(f"model {args.model} conf {args.conf}")
    for b, (k, n) in found.items():
        if n:
            print(f"  signal {b[0]}-{b[1]} px tall: found {k}/{n} ({100 * k / n:.0f}%)")
    total = sum(v[1] for v in found.values())
    print(f"  walk/hand mixed up: {wrong_class} of {total} (hand read as walk: {hand_as_walk})")
    print(f"  boxes on nothing: {false_alarms}; empty tiles with a false alarm: {neg_tiles_with_alarm}/{neg_tiles}")


if __name__ == "__main__":
    main()
