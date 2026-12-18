# Status

_Last updated: 2026-12-18_

## Where things stand

The project is in planning. The repo holds the README, the MIT license, a
`.gitignore` set up for Flutter, and this `docs/` folder with the build plan
([PLAN.md](PLAN.md)). No application code yet.

The goal: a Flutter app for iOS and Android that helps blind and low-vision
people cross the street. The camera reads the pedestrian signal and the app
tells the user by speech and vibration whether to walk. It must work well
with VoiceOver and TalkBack. US signals come first.

## Next steps

1. Scaffold the Flutter app (milestone 1 in the plan).
2. Add GitHub Actions CI: format, analyze, test, Android build, iOS
   no-codesign build.
3. Build the accessible app shell with a fake classifier (milestone 2).
4. Write the signal state machine with unit tests (milestone 3).
5. Survey public pedestrian-signal datasets and their licenses; plan US data
   collection (milestone 4).

## Open questions

- **App store accounts:** releasing to TestFlight and Google Play needs an
  Apple Developer Program account and a Google Play Console account. Do you
  have these, or should CD stop at building artifacts for now?
- **App IDs:** what bundle ID / application ID should the app use
  (for example `io.github.orghon.crosswalk_eyes`)?
- **Minimum OS versions:** which oldest iOS and Android versions should be
  supported? This affects which phones can run the model.
- **Model licensing:** which detector family to use, given the app is MIT
  licensed (avoid AGPL models unless the license changes).
- **Training data:** existing datasets vs. collecting US footage, and where
  the training code should live (`training/` here or a separate repo).
- **Testers:** who can help with field testing (blind and low-vision users,
  an orientation and mobility specialist)?
- **Countdown timers:** read the countdown numbers in v1, or leave for later?
