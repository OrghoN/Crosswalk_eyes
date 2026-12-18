# Signal detection model

_Last updated: 2026-12-18_

## What it does

A YOLOv8n object detector finds pedestrian signal heads in a camera frame
and labels each lit symbol as **walk** (the white walking person) or
**don't walk** (the orange hand, steady or flashing). The app's state
machine (`lib/signal/signal_tracker.dart`) turns the per-frame results into
"walk", "flashing don't walk", "don't walk" or "unknown", and only says walk
after several confident frames in a row.

## File and format

- App asset: `assets/models/ped_signal.tflite` (TensorFlow Lite, float32).
- Input: `[1, 3, 640, 640]`, channels first, RGB scaled to 0 to 1. The app
  letterboxes each crop with grey (114/255) padding.
- Output: `[1, 6, 8400]`. Rows 0 to 3 are box centre x, centre y, width and
  height as fractions of 640; rows 4 and 5 are the class scores for
  don't walk (class 0) and walk (class 1), already passed through a sigmoid.
- Decoding and non-maximum suppression are in `lib/detection/yolo_decoder.dart`.
  `training/reference_decode.py` does the same in Python and was used to
  check the conversion.

## Where it came from

1. **Starting weights:** the YOLOv8n model from
   [OmarElalaily/UGV-Pedestrian-Traffic-Sign-Detection](https://github.com/OmarElalaily/UGV-Pedestrian-Traffic-Sign-Detection)
   (MIT license), trained on close-up photos of US pedestrian signals from
   two Roboflow datasets.
2. **Conversion:** exported with Ultralytics to TensorFlow Lite (LiteRT) at
   640 x 640, float32. On two test photos the converted model's boxes and
   scores matched the original PyTorch model's to within about 1 pixel and
   0.02.
3. **Fine-tune for distance:** the original model only finds a signal when
   it is roughly 60 to 100 pixels tall in the model's input, which at 1x zoom
   means standing a few metres away. A signal across a 20 m street is about
   17 pixels tall in a 1080-pixel-wide frame. So the model is being
   fine-tuned on 4,000 computer-drawn scenes (`training/synth/`): US-style
   signal faces in several layouts and styles, mostly 7 to 60 pixels tall,
   pasted into street photos from the PASCAL VOC 2007 dataset, with car
   lights, lamps and signs as distractors, blur, noise, night and dusk.

## How well it works

| Test | Original model | Fine-tuned |
| --- | --- | --- |
| Drawn far-away signals, mAP@0.5 (600 images, not trained on) | 0.13 | 0.67 after 1 of 15 rounds; final number to come |

These numbers are on computer-drawn signals, so they show the model learned
small signals, not how it does on real streets. **Real-world accuracy is
unknown until field testing.** The "Show detection boxes" setting draws what
the model sees, to help with that.

## Known limits

- Trained only on US-style signals.
- No real photos of distant signals yet; drawn signals look cleaner than
  real ones.
- Glare, rain, night and signals partly hidden by poles or trees are likely
  weak spots.
- It does not read countdown numbers and does not judge traffic. Turning
  cars are the user's to check.

## License caveat

The starting weights are MIT. They were trained with Ultralytics, which is
AGPL-3.0, and Ultralytics says models trained with it fall under AGPL unless
you hold an enterprise license. The Roboflow training photos have unstated
licenses. Before a store release, confirm these or retrain from scratch with
data and tools under clear licenses.
