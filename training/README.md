# Training tools

Tools used to build and check the signal model. See
[docs/MODEL.md](../docs/MODEL.md) for the model itself.

## Set up

```
python3 -m venv .venv && . .venv/bin/activate
pip install ultralytics litert-torch ai-edge-litert pillow
```

## Make drawn training scenes

`synth/make_dataset.py` pastes computer-drawn US signals into background
photos and writes a YOLO dataset (images, labels and `data.yaml`).
Backgrounds can be any street photos; PASCAL VOC 2007 was used.

```
python synth/make_dataset.py --bg-train BG_TRAIN_DIR --bg-val BG_VAL_DIR \
  --out ds --train 4000 --val 600 --seed 1
```

`synth/render_signals.py` draws the signal faces and is imported by the
dataset script.

## Fine-tune

```
yolo train model=ped.pt data=ds/data.yaml imgsz=640 epochs=15 batch=16 \
  optimizer=AdamW lr0=0.0007 lrf=0.1 cos_lr=True warmup_epochs=1 \
  hsv_h=0.005 hsv_s=0.4 hsv_v=0.4 scale=0.4 fliplr=0.5 close_mosaic=3
```

Keep `hsv_h` low: colour is how walk and don't walk differ.

## Export and check

```
yolo export model=best.pt format=litert imgsz=640
python reference_decode.py best_float32.tflite photo.jpg
```

Compare the printed boxes with `yolo predict model=best.pt source=photo.jpg`.

## Real photos

`real/make_tlony_tiles.py` cuts Traffic Lights of New York photos into
640 x 640 tiles around each pedestrian signal; `real/recall_by_size.py`
reports what share of signals a model finds, split by size.

```
python real/make_tlony_tiles.py TLONY_DIR tiles --per-signal 6 --seed 1
python real/recall_by_size.py best.pt tiles --conf 0.35
```
