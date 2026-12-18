# Decisions

One entry per decision, newest first. Each entry says what was decided,
the options considered and why this one won.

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
