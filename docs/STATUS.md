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
  phone (TensorFlow Lite). It looks at two centred crops of each frame (60%
  and 30% of the width) to catch signals across the street. On slow phones
  it switches to one crop, and the tracker's hold times follow the frame
  rate, so phones from the last 5 years keep up. If the model can't load,
  the app falls back to a simple colour detector and says so.
- **Model:** started from an MIT-licensed pedestrian-signal model, then
  fine-tuned on computer-drawn far-away signals and on 128 real New York
  street photos. On 23 set-aside New York photos it finds 61% of medium and
  77% of large signals, 30% of small ones, and never read a hand as walk.
  See [MODEL.md](MODEL.md).
- **CI:** format, analyze, unit tests, Android release APK (uploaded as an
  artifact), iOS build without signing.

**Not safe to rely on yet.** Accuracy on real streets is unknown until it
is field-tested. Always check traffic yourself.

## Next steps

1. Field-test on real crosswalks with "Show detection boxes" on; note what
   it misses and what it gets wrong.
2. Gather a few thousand real photos of US signals from where a pedestrian
   stands (the owner's own photos or videos in a Google Drive folder, or
   Roboflow datasets with a Roboflow account) and retrain on them.
3. Use a fixed signing key so a new APK installs over the old one.
4. Store releases: TestFlight and Google Play internal testing, once the
   owner sets up the accounts.

## Open questions

- **Model license:** the starting weights are MIT, but they were trained
  with Ultralytics (AGPL-3.0) and the training photos came from Roboflow
  datasets whose licenses aren't stated. Before a store release, either
  confirm these or retrain from scratch on data and tools with clear
  licenses.
- **Real training data:** Hugging Face is now reachable and Traffic Lights of
  New York is used. Roboflow datasets need a Roboflow account and API key.
  The owner's own crosswalk photos would help most.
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
- Support phones released in the last 5 years (owner, Dec 18). Flutter's
  default minimum Android and iOS versions already cover them; slow-phone
  mode keeps budget phones responsive.
- Training code lives in `training/` in this repo.
