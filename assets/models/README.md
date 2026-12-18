# Models

`ped_signal.tflite` is the pedestrian signal detector the app loads
(see `lib/detection/model_detector.dart`). It is a YOLOv8n model:

- input: 1 x 3 x 640 x 640, RGB, values 0 to 1, channels first
- output: 1 x 6 x 8400: box centre x, centre y, width, height (fractions of
  the input), then a score for each class
- classes: 0 = DON'T WALK (lit hand), 1 = WALK (lit walking person)

How it was made, and how well it does, is in `docs/MODEL.md`.
If the file is missing, the app falls back to a simple colour detector.
