# Changelog

Newest entries first.

## 2026-12-18

- Put the fine-tuned model in the app (`assets/models/ped_signal.tflite`).
  On 23 set-aside New York photos: mAP@0.5 0.31 (was 0.002); finds 61% of
  40 to 80 px signals and 77% of larger ones; never read a hand as walk.
- Crops are now 60% and 30% of the frame's width (were 100% and 50%), so
  signals across the street look about twice as big to the model.
- Slow-phone mode: if frames average over 0.9 s, the app looks at one crop;
  the tracker's hold times stretch to 1.5 frame gaps.
- Added `training/real/`: tile maker for Traffic Lights of New York and a
  test that reports what share of signals is found by size.
- Added the trained-model detector: YOLOv8n in TensorFlow Lite, run on two
  crops per frame (whole frame and centre half), with box decoding and
  non-maximum suppression in Dart. Falls back to the colour detector if the
  model can't load.
- Added camera zoom (1x, 2x, 3x; default 2x), a "Use the trained model"
  switch and a "Show detection boxes" overlay for field testing.
- Added `training/`: a reference decoder in Python and a generator for
  computer-drawn US signals pasted into street photos, used to retrain the
  model for far-away signals.
- Added `docs/MODEL.md` (where the model came from, how it was converted and
  tested, and its limits).
- CI: Android release builds skip lint (it crashed on a camera plugin file),
  keep TensorFlow Lite classes from R8 shrinking and allow
  tflite_flutter's mixed JVM targets. Raised the Dart SDK floor to 3.8 so
  the formatter's style matches CI.
- Added the Flutter app prototype: scan screen, speech and vibration
  feedback, VoiceOver and TalkBack support, onboarding, settings, the signal
  state machine and unit tests, plus GitHub Actions CI.

## 2026-12-18 (earlier)

- Added `docs/PLAN.md`: the plan for a Flutter app (iOS and Android) that
  reads US pedestrian signals with the camera and gives speech and haptic
  feedback, with VoiceOver and TalkBack support and GitHub Actions CI/CD.
- Recorded the first decisions in `DECISIONS.md` (Flutter, GitHub Actions,
  US signals first, on-device processing).
- Updated `STATUS.md` with next steps and open questions.
- Narrowed the `.gitignore` to Flutter, Dart, Android, iOS and the Python
  training tools; model files under `assets/models/` are now tracked.
- Added a `.gitignore` covering OS and editor files, secrets, logs, Python,
  Node, Android, iOS and machine learning artifacts. The stack isn't chosen
  yet, so it is broad for now.
- Added `docs/` with `README.md`, `STATUS.md`, `CHANGELOG.md`, `DECISIONS.md`
  and a `notes/` folder for working notes.
