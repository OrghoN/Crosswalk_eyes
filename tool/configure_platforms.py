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


PROGUARD_RULES = """# Keep TensorFlow Lite / LiteRT classes used through reflection and JNI.
-keep class org.tensorflow.lite.** { *; }
-dontwarn org.tensorflow.lite.**
-keep class com.google.ai.edge.litert.** { *; }
-dontwarn com.google.ai.edge.litert.**
"""


def configure_android_gradle() -> None:
    gradle = ROOT / "android/app/build.gradle.kts"
    groovy = False
    if not gradle.exists():
        gradle = ROOT / "android/app/build.gradle"
        groovy = True
    if not gradle.exists():
        print("No Android app build file, skipping", file=sys.stderr)
        return
    text = gradle.read_text()
    original = text

    # Android lint crashes on one of the camera plugin's Java files during
    # release builds (a lint bug), so don't run it as part of the build.
    if "checkReleaseBuilds" not in text:
        lint = (
            "    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }\n"
            if not groovy
            else "    lint {\n        checkReleaseBuilds false\n        abortOnError false\n    }\n"
        )
        text = re.sub(r"(\nandroid\s*\{\n)", r"\1" + lint.replace("\\", "\\\\"), text, count=1)

    if "proguard-rules.pro" not in text:
        line = (
            '            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")\n'
            if not groovy
            else "            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'\n"
        )
        text = re.sub(r"(\n\s*release\s*\{\n)", r"\1" + line, text, count=1)

    if text != original:
        gradle.write_text(text)
        print("Updated", gradle.relative_to(ROOT))

    rules = ROOT / "android/app/proguard-rules.pro"
    if not rules.exists() or "org.tensorflow.lite" not in rules.read_text():
        existing = rules.read_text() if rules.exists() else ""
        rules.write_text(existing + PROGUARD_RULES)
        print("Updated", rules.relative_to(ROOT))

    # tflite_flutter builds its Java at JVM 11 and its Kotlin at 17, which the
    # Kotlin plugin rejects by default. Both run fine on Android, so warn only.
    props = ROOT / "android/gradle.properties"
    existing = props.read_text() if props.exists() else ""
    if "kotlin.jvm.target.validation.mode" not in existing:
        sep = "" if existing.endswith("\n") or not existing else "\n"
        props.write_text(existing + sep + "kotlin.jvm.target.validation.mode=warning\n")
        print("Updated", props.relative_to(ROOT))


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
    configure_android_gradle()
    configure_ios()
