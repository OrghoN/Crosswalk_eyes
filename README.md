# Crosswalk_eyes
An app that helps blind people cross streets by checking whether they're allowed to walk on the crosswalk now based on the light

**This is a prototype. It is not safe to rely on for crossing. Always check
traffic yourself.**

## Install on your phone (Android)

1. Open the repo's **Actions** tab, pick the latest green **CI** run on
   `main`, and download the `crosswalk-eyes-android-apk` artifact (a zip).
2. Unzip it on your phone and open the `.apk` file. Android asks you to allow
   installs from the app you opened it with (Files or Chrome); allow it.
3. Each CI build is signed with a different temporary key, so uninstall the
   old version before installing a newer one.

iPhone builds need an Apple Developer account for signing and aren't
available yet.

## Docs

- [docs/STATUS.md](docs/STATUS.md): where things stand, next steps, open questions
- [docs/PLAN.md](docs/PLAN.md): the build plan
- [docs/MODEL.md](docs/MODEL.md): the signal model
- [docs/CHANGELOG.md](docs/CHANGELOG.md): what's been done

