# Decisions

One entry per decision, newest first. Each entry says what was decided,
the options considered and why this one won.

## 2026-12-18: Sideload the APK from CI for now

**Decision:** CI uploads a release APK as a workflow artifact that the owner
installs directly, without Google Play.
**Why:** the owner asked for an app they can install before setting up the
store accounts.

## 2026-12-18: Zoom and centre crop for distant signals

**Decision:** default the camera to 2x zoom and run the model on the whole
frame and on the centre half of it.
**Why:** a signal across the street is only about 15 to 20 pixels tall in a
normal frame, and the model needs it near 60 pixels or more. Zoom and the
crop make it several times bigger at the cost of a narrower view and twice
the work per frame.

## 2026-12-18: Start from a pretrained model, fine-tune on drawn signals

**Decision:** start from an MIT-licensed YOLOv8n pedestrian-signal model and
fine-tune it on computer-drawn far-away US signals.
**Options considered:** train from scratch (no data); pretrained model
as is (misses distant signals); fine-tune on drawn signals (chosen); real
photos (hosts blocked here).
**Why:** it gives a usable model now. Real photos should replace the drawn
ones when available. See MODEL.md for the license caveat.

## 2026-12-18: App ID io.github.orghon.crosswalk_eyes

**Decision:** use `io.github.orghon.crosswalk_eyes` for the Android
application ID and iOS bundle ID.
**Why:** based on the GitHub account, needs no domain, and can be changed
before the first store release.

## 2026-12-18: On-device processing only

**Decision:** camera frames are analysed on the phone and never uploaded.
**Options considered:** on-device model; cloud inference.
**Why:** works without signal or data, keeps latency low at the curb, and
protects the privacy of users and bystanders.

## 2026-12-18: Start with United States pedestrian signals

**Decision:** the first versions recognise US (MUTCD) pedestrian signals only.
**Why:** the owner asked to start with the US and expand internationally
later. One signal standard keeps the first model and dataset focused.

## 2026-12-18: CI/CD with GitHub Actions

**Decision:** build, test and release pipelines run on GitHub Actions.
**Why:** chosen by the owner; the code already lives on GitHub.

## 2026-12-18: Flutter for iOS and Android

**Decision:** build the app in Flutter, one codebase for iOS and Android.
**Options considered:** Flutter; separate native apps; React Native.
**Why:** chosen by the owner. One codebase covers both platforms, and
Flutter's `Semantics` system supports VoiceOver and TalkBack.
