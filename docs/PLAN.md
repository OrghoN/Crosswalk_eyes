# Crosswalk_eyes: plan for building the app

_Written: 2026-12-18. Keep this file current as the plan changes, and log
changes in [CHANGELOG.md](CHANGELOG.md)._

## 1. Goal

A phone app that helps blind and low-vision pedestrians cross the street.
The user points the phone's camera at the crosswalk. The app finds the
pedestrian signal across the street, works out whether it shows WALK or
DON'T WALK, and tells the user by speech and vibration.

Scope for the first versions:

- **Platforms:** iOS and Android, from one Flutter codebase.
- **Region:** United States pedestrian signals only. International signals
  come later.
- **Accessibility:** works well with VoiceOver (iOS) and TalkBack (Android),
  and can be used without looking at the screen at all.
- **Delivery:** continuous integration and continuous deployment with
  GitHub Actions.

## 2. Safety principles

Crossing the street is dangerous, and a wrong "walk" can hurt someone. These
rules come before every other design choice.

1. **Never guess "walk".** The app only says WALK when it is confident, over
   several consecutive frames. Anything else is reported as "not sure" or
   "don't walk".
2. **Say when it can't see.** If the signal is lost, blocked, out of frame,
   blurred or too dark, the app says so plainly instead of repeating the last
   answer.
3. **Stale answers expire.** A WALK announcement is only valid for a short
   time. After that the app re-checks or falls silent rather than letting an
   old answer stand.
4. **Flashing hand means don't start.** A flashing DON'T WALK (and a running
   countdown) means the crossing time is ending. The app tells the user not to
   start crossing.
5. **It reads the signal, not the traffic.** The app does not detect cars,
   turning vehicles or bikes. The app and its onboarding say this clearly:
   it adds information, and does not replace the cane, guide dog, orientation
   and mobility skills, or listening to traffic.
6. **On-device only.** Camera frames are processed on the phone and never
   uploaded. The app works without a network connection.
7. **Test with the people it's for.** Field tests with blind and low-vision
   users, and ideally an orientation and mobility (O&M) specialist, happen
   before any public release.

## 3. What US pedestrian signals look like

US pedestrian signal heads follow the federal Manual on Uniform Traffic
Control Devices (MUTCD). The states the app needs to recognise:

| Signal shown | Meaning | What the app says |
| --- | --- | --- |
| Steady walking person (white) | Walk interval: you may start crossing | "Walk" |
| Flashing upraised hand (orange), often with a countdown | Crossing time is ending: don't start, finish if already crossing | "Don't start, signal is changing" (plus seconds left, later) |
| Steady upraised hand (orange) | Don't walk | "Don't walk" |
| Dark, blocked or not found | Unknown | "Can't see the signal" |

Things that vary and the model must handle:

- Older signals with the words WALK / DONT WALK instead of symbols.
- Countdown displays next to the hand (number reading can come in a later
  version).
- LED and older incandescent signal heads, different housings and visors.
- Day, night, glare, rain, snow, signals far away, at an angle, or several
  signals in view at once (the one across the street is the one that counts).

Some intersections also have accessible pedestrian signals (APS) that make
sounds. The app should not drown those out (see section 6).

## 4. Architecture

```
Camera stream ──> Frame sampler ──> Detector (on-device model)
                                         │
                                         ▼
                              Signal tracker + state machine
                       (picks the signal, smooths over frames,
                        detects flashing, applies safety rules)
                                         │
                                         ▼
                        Feedback layer: speech, haptics, tones,
                        screen-reader announcements, on-screen text
```

### 4.1 Flutter app

- **Camera:** the `camera` plugin, streaming frames from the back camera.
  Sample a few frames per second rather than every frame, to save battery.
- **Inference:** an on-device object detection model in TensorFlow Lite
  format, run through `tflite_flutter` (or a platform channel to native code
  if performance needs it). Run inference in a background isolate so the UI
  and screen reader stay responsive.
- **State management:** keep it simple at first (for example `ValueNotifier`
  or Riverpod). Decide when scaffolding.
- **Screen on:** keep the screen awake while scanning (`wakelock_plus`).
- **Speech and haptics:** `flutter_tts` for spoken messages, the platform
  haptics for vibration patterns.

Package choices above are starting points to confirm when scaffolding
(maintenance status, licenses, iOS and Android support).

### 4.2 Signal tracker and state machine

States: `searching`, `walk`, `flashingDontWalk`, `dontWalk`, `unknown`.

- **Choosing the signal:** prefer the largest, most central pedestrian signal
  facing the camera. If two signals disagree, report `unknown`.
- **Smoothing:** require the same class over N consecutive sampled frames
  before changing state (N tuned in testing). Moving into `walk` needs a
  stricter threshold than moving out of it.
- **Flashing detection:** track whether the hand is lit or dark over a short
  window. Regular on/off means `flashingDontWalk`.
- **Timeouts:** drop to `unknown` if the signal isn't seen for a short time.

This logic is plain Dart with no camera or model dependency, so it can be
unit tested thoroughly with recorded or synthetic frame sequences.

### 4.3 Model

- **Task:** detect pedestrian signal heads and classify each as walk, hand,
  or off/unknown. Countdown numbers come later.
- **Candidate models:** a small mobile detector (for example an SSD or
  EfficientDet-Lite style model, or a small YOLO-family model). Check the
  license before choosing: some popular detectors are AGPL, which doesn't fit
  well with this MIT-licensed app.
- **Training:** in Python, kept in a `training/` folder (or a separate repo),
  exporting a `.tflite` file into the app's `assets/models/`. Large datasets
  and checkpoints stay out of git (see `.gitignore`).
- **Data:**
  - Look for existing public pedestrian-signal datasets and check their
    licenses and where they were recorded (non-US data helps less).
  - Collect US data: short videos from many cities, times of day and
    weather, then label frames. Record where and when each clip was taken.
  - Keep a held-out test set of whole intersections the model never saw.
- **Metrics that matter:** the false "walk" rate comes first and should be
  as close to zero as possible. Then recall for walk, and latency on
  mid-range phones.

## 5. User experience without sight

- **One main action:** open the app and it starts scanning. A single large
  button pauses and resumes.
- **Aiming help:** when a signal is found off-centre, short cues such as
  "signal to your left" or a tone that changes with position help the user
  point the phone.
- **Clear, short messages:** "Walk", "Don't walk", "Signal changing, don't
  start", "Can't see the signal". No visual-only information.
- **Haptics:** distinct vibration patterns for walk and don't walk, so the
  app is usable in loud traffic or with the phone's sound off.
- **Settings:** speech rate, voice, haptics on/off, tones on/off, and
  whether to announce every change or only walk.
- **Onboarding:** spoken, skippable, explains what the app can and can't do
  (section 2, point 5) and how to hold the phone.

## 6. VoiceOver and TalkBack

- Give every control a clear `Semantics` label and hint. Hide decorative
  widgets from the screen reader. Group related information so each swipe
  lands on something meaningful.
- Announce state changes with `SemanticsService.announce` when a screen
  reader is on, so they come through the user's own screen reader voice and
  settings. When no screen reader is on, use `flutter_tts` directly.
  Avoid speaking twice when both could fire.
- Keep announcements short and don't repeat the same state, so the screen
  reader isn't flooded.
- Respect system settings: text size, bold text, reduced motion, high
  contrast.
- Duck rather than block other audio, and keep messages short, so the user
  can still hear traffic and accessible pedestrian signals.
- Tap targets at least 48x48 (Android) / 44x44 points (iOS).
- **Testing:**
  - Automated: Flutter's accessibility guideline checks in widget tests
    (`androidTapTargetGuideline`, `iOSTapTargetGuideline`,
    `labeledTapTargetGuideline`, `textContrastGuideline`).
  - Manual: a checklist run with VoiceOver on an iPhone and TalkBack on an
    Android phone before each release, kept in `docs/`.

## 7. CI/CD with GitHub Actions

### 7.1 Continuous integration (every push and pull request)

- `dart format --set-exit-if-changed` and `flutter analyze`.
- `flutter test` with coverage, including the state machine tests and the
  accessibility guideline tests.
- Build an Android debug APK on an Ubuntu runner.
- Build iOS without code signing (`flutter build ios --no-codesign`) on a
  macOS runner, so iOS breakage is caught early.
- Pin the Flutter version in one place (for example with
  `subosito/flutter-action` and a version file) so local and CI builds match.
- Cache pub and Gradle downloads to keep runs fast.

### 7.2 Continuous deployment (on a version tag, for example `v0.1.0`)

- **Android:** build a signed app bundle (`.aab`) and upload it to the Google
  Play internal testing track.
- **iOS:** build a signed `.ipa` and upload it to TestFlight using an App
  Store Connect API key (fastlane is a common way to do this).
- Signing keys and API keys live in GitHub Actions secrets, never in the
  repo.
- This needs an Apple Developer Program account and a Google Play Console
  account, which only the owner can set up (see open questions in
  [STATUS.md](STATUS.md)).

## 8. Milestones

| # | Milestone | Done when |
| --- | --- | --- |
| 0 | Plan and docs | This plan and the docs folder are in the repo |
| 1 | Flutter scaffold and CI | App builds on iOS and Android in GitHub Actions; format, analyze and tests run on every PR |
| 2 | Accessible app shell | Camera preview, scan/pause button, speech and haptics, full VoiceOver and TalkBack support, driven by a fake classifier |
| 3 | State machine | Smoothing, flashing detection, timeouts and safety rules, fully unit tested |
| 4 | Model v0 | First US pedestrian-signal detector trained, evaluated, exported to TFLite |
| 5 | On-device integration | Real model running in the app at a usable frame rate on mid-range phones |
| 6 | CD to testers | Tagged builds go to TestFlight and Play internal testing automatically |
| 7 | Field testing | Sessions with blind and low-vision testers; findings fed back into the model and UX |
| 8 | Wider release | Public beta, then later countdown reading and other countries |

## 9. Repository layout (planned)

```
lib/                 Flutter app code
  camera/            camera stream and frame sampling
  detection/         model loading and inference
  signal/            tracker and state machine (pure Dart)
  feedback/          speech, haptics, screen-reader announcements
  ui/                screens and accessible widgets
assets/models/       exported .tflite model(s)
test/                unit and widget tests
integration_test/    on-device tests
training/            Python training and export scripts (or a separate repo)
.github/workflows/   CI and CD pipelines
docs/                plan, status, changelog, decisions, notes
```
