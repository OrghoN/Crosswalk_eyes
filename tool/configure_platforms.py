"""Applies Crosswalk Eyes settings to the generated Android and iOS projects.

Idempotent: running it twice changes nothing the second time.
"""

import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP_NAME = "Crosswalk Eyes"
CAMERA_REASON = (
    "Crosswalk Eyes uses the camera to read the pedestrian signal across "
    "the street. Images stay on your phone."
)


def configure_android() -> None:
    manifest = ROOT / "android/app/src/main/AndroidManifest.xml"
    if not manifest.exists():
        print("No Android manifest, skipping", file=sys.stderr)
        return
    text = manifest.read_text()
    original = text

    if "android.permission.CAMERA" not in text:
        text = re.sub(
            r"(<manifest[^>]*>)",
            r'\1\n    <uses-permission android:name="android.permission.CAMERA" />'
            '\n    <uses-feature android:name="android.hardware.camera" '
            'android:required="true" />',
            text,
            count=1,
        )

    text = re.sub(r'android:label="[^"]*"', f'android:label="{APP_NAME}"', text, count=1)

    # Android 11+ needs to see text-to-speech engines.
    if "android.intent.action.TTS_SERVICE" not in text:
        tts_query = (
            "        <intent>\n"
            '            <action android:name="android.intent.action.TTS_SERVICE" />\n'
            "        </intent>\n"
        )
        if "<queries>" in text:
            text = text.replace("<queries>\n", "<queries>\n" + tts_query, 1)
        else:
            text = text.replace(
                "</manifest>", "    <queries>\n" + tts_query + "    </queries>\n</manifest>", 1
            )

    if text != original:
        manifest.write_text(text)
        print("Updated", manifest.relative_to(ROOT))


def configure_ios() -> None:
    info = ROOT / "ios/Runner/Info.plist"
    if not info.exists():
        print("No iOS Info.plist, skipping", file=sys.stderr)
        return
    with info.open("rb") as f:
        data = plistlib.load(f)
    wanted = {
        "CFBundleDisplayName": APP_NAME,
        "NSCameraUsageDescription": CAMERA_REASON,
        # The camera plugin may ask for this even with audio off.
        "NSMicrophoneUsageDescription": "Crosswalk Eyes does not record sound.",
        "UISupportedInterfaceOrientations": ["UIInterfaceOrientationPortrait"],
    }
    changed = False
    for key, value in wanted.items():
        if data.get(key) != value:
            data[key] = value
            changed = True
    if changed:
        with info.open("wb") as f:
            plistlib.dump(data, f)
        print("Updated", info.relative_to(ROOT))


if __name__ == "__main__":
    configure_android()
    configure_ios()
