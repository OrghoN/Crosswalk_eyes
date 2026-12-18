# Status

_Last updated: 2026-12-18_

## Where things stand

A working prototype of the Flutter app is in the repo, and CI builds an
Android APK you can install on your own phone (see "Install on your phone"
in the [README](../README.md)).

- **App:** camera scan screen, speech and vibration feedback, VoiceOver and
  TalkBack labels and announcements, onboarding, settings (speech rate,
  vibration, camera zoom, demo mode, detection boxes) and a signal state
  machine that never guesses "walk".
- **Detection:** a small YOLOv8n model reads US pedestrian signals on the
  phone (TensorFlow Lite). It looks at each frame twice, once whole and once
  zoomed into the centre, to catch distant signals. If the model can't load,
  the app falls back to a simple colour detector and says so.
- **Model:** started from an MIT-licensed pedestrian-signal model trained on
  close-up US photos. It is being retrained on computer-drawn far-away
  signals because the original only reads signals a few metres away. See
  [MODEL.md](MODEL.md).
- **CI:** format, analyze, unit tests, Android release APK (uploaded as an
  artifact), iOS build without signing.

**Not safe to rely on yet.** Accuracy on real streets is unknown until it
is field-tested. Always check traffic yourself.

## Next steps

1. Finish the far-away-signal retrain, check it, and put it in the app.
2. Field-test on real crosswalks with "Show detection boxes" on; note what
   it misses and what it gets wrong.
3. Gather real photos of US signals at curb distance (the owner's own photos
   in a Google Drive folder, or public datasets if their hosts are allowed)
   and retrain on them.
4. Use a fixed signing key so a new APK installs over the old one.
5. Store releases: TestFlight and Google Play internal testing, once the
   owner sets up the accounts.

## Open questions

- **Model license:** the starting weights are MIT, but they were trained
  with Ultralytics (AGPL-3.0) and the training photos came from Roboflow
  datasets whose licenses aren't stated. Before a store release, either
  confirm these or retrain from scratch on data and tools with clear
  licenses.
- **Real training data:** photo hosts like Roboflow and Hugging Face are
  blocked from the build environment. Options: the owner's own photos, or
  allowing those hosts.
- **Signing key:** CI signs the APK with a throwaway debug key, so each new
  build has to replace the old one by uninstalling first. A fixed key needs a
  GitHub secret the owner adds.
- **App store accounts:** an Apple Developer Program account and a Google
  Play Console account are needed for store releases.
- **Testers:** blind and low-vision users and an orientation and mobility
  specialist for field testing.
- **Countdown timers:** reading the countdown numbers is left for later.

## Settled

- App ID: `io.github.orghon.crosswalk_eyes`.
- Minimum Android and iOS versions are Flutter's template defaults for now.
- Training code lives in `training/` in this repo.
