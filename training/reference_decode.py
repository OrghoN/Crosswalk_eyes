"""Reference decoder for the pedestrian signal model.

This mirrors what the app does in Dart (lib/detection/yolo_decoder.dart):
letterbox to 640x640 with grey padding, scale to 0..1, NCHW layout, run the
model, keep boxes above a score threshold and remove overlaps (NMS).

Usage: python -I reference_decode.py MODEL.tflite IMAGE [IMAGE ...]
"""
import sys

import numpy as np
from PIL import Image

CLASSES = ['dont_walk', 'walk']  # model classes 0 ped_light_stop, 1 ped_light_go
SIZE = 640


def letterbox(img, size=SIZE):
    w, h = img.size
    scale = min(size / w, size / h)
    nw, nh = round(w * scale), round(h * scale)
    canvas = Image.new('RGB', (size, size), (114, 114, 114))
    pad_x, pad_y = (size - nw) // 2, (size - nh) // 2
    canvas.paste(img.resize((nw, nh), Image.BILINEAR), (pad_x, pad_y))
    return canvas, scale, pad_x, pad_y


def iou(a, b):
    x1, y1 = max(a[0], b[0]), max(a[1], b[1])
    x2, y2 = min(a[2], b[2]), min(a[3], b[3])
    inter = max(0.0, x2 - x1) * max(0.0, y2 - y1)
    area = (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1])
    return inter / (area - inter + 1e-9)


def decode(out, score_thresh=0.25, iou_thresh=0.45):
    """out has shape (6, N): cx, cy, w, h, score_dont_walk, score_walk.

    The exported model gives box coordinates as fractions of the 640 input,
    so they are scaled to pixels here.
    """
    scores = out[4:]
    cls = scores.argmax(0)
    best = scores.max(0)
    keep = np.where(best >= score_thresh)[0]
    boxes = []
    for i in keep[np.argsort(-best[keep])]:
        cx, cy, w, h = out[:4, i] * SIZE
        box = (cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2)
        if all(iou(box, k[0]) < iou_thresh for k in boxes):
            boxes.append((box, int(cls[i]), float(best[i])))
    return boxes


def run(interp, img):
    lb, scale, px, py = letterbox(img.convert('RGB'))
    x = np.asarray(lb, dtype=np.float32).transpose(2, 0, 1)[None] / 255.0
    inp = interp.get_input_details()[0]
    interp.set_tensor(inp['index'], x)
    interp.invoke()
    out = interp.get_tensor(interp.get_output_details()[0]['index'])[0]
    dets = []
    for (x1, y1, x2, y2), c, s in decode(out):
        dets.append(((
            (x1 - px) / scale, (y1 - py) / scale,
            (x2 - px) / scale, (y2 - py) / scale), CLASSES[c], s))
    return dets


def load(model_path):
    from ai_edge_litert.interpreter import Interpreter
    interp = Interpreter(model_path)
    interp.allocate_tensors()
    return interp


if __name__ == '__main__':
    interp = load(sys.argv[1])
    for path in sys.argv[2:]:
        for box, name, score in run(interp, Image.open(path)):
            print(path, name, round(score, 3), [round(v) for v in box])
