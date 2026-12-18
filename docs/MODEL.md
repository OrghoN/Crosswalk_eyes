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
   it is roughly 60 to 100 pixels tall in the model's input. A signal across
   a 20 m street is about 17 pixels tall in a 1080-pixel-wide frame at 1x
   zoom. So the model was first fine-tuned for 5 rounds on 4,000
   computer-drawn scenes (`training/synth/`): US-style signal faces, mostly 7
   to 60 pixels tall, pasted into PASCAL VOC 2007 photos with car lights,
   lamps and signs as distractors, blur, noise, night and dusk.
4. **Fine-tune on real photos:** then 12 rounds on a mix of 2,200 drawn
   scenes and 1,327 tiles cut from the 128 training photos of
   [Traffic Lights of New York](https://huggingface.co/datasets/mehmetkeremturkcan/traffic-lights-of-new-york)
   (MIT license; photos from Unsplash), each shown twice
   (`training/real/make_tlony_tiles.py`). Tiles are 640 x 640 squares around
   each signal at random scales, so the signal is 10 to 120 pixels tall,
   plus tiles with no pedestrian signal.

## How well it works

Tested on 313 tiles cut from TLoNY's 23 validation photos, which were never
used in training (427 signals: 265 hand, 162 walk).

| Model | mAP@0.5 |
| --- | --- |
| Original (close-up photos only) | 0.002 |
| After drawn signals only | 0.004 |
| After drawn and real photos (in the app) | 0.31 |

The app's model, counting a signal as found when the right symbol is boxed
at a score of 0.35 or more (the app's threshold):

| Signal height in the model's 640 input | Found |
| --- | --- |
| under 20 px | 2% (4 of 187) |
| 20 to 40 px | 30% (35 of 118) |
| 40 to 80 px | 61% (56 of 92) |
| 80 px or more | 77% (23 of 30) |

- It never read a hand as walk in this test; it mixed the two up once in 427.
- It drew 30 boxes where no signal was labelled. Some of those are real
  signals the dataset marks as "unclear", so the true false alarm rate is
  lower; 2 of the 73 tiles with no pedestrian signal got a false box.
- Run the test with `training/real/recall_by_size.py`.

What this means at the curb: the app zooms 2x and looks at two centred
crops (60% and 30% of the frame's width). A signal across a 20 m street then
lands at about 35 and 70 pixels, in the 30% to 61% range above per frame.
The tracker needs 4 walk frames in a row before it says walk, so it will
often be slow to say walk, or not say it, rather than say it wrongly.

**Real-world accuracy on your own streets is still unknown.** 23 test photos
from one city is a small test. The "Show detection boxes" setting draws what
the model sees, to help field testing.

## Known limits

- Trained only on US-style signals.
- Only 128 real training photos, all from New York. It needs a few
  thousand real photos, from where a pedestrian stands, to be dependable.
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
