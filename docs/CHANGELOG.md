# Changelog

Newest entries first.

## 2026-12-18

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
