#!/usr/bin/env python3
"""Configure and verify Android components required by just_audio_background."""

from pathlib import Path
import re


def configure_android_audio(root: Path) -> None:
    manifest = root / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
    activity = root / "android" / "app" / "src" / "main" / "kotlin" / "com" / "rongyin" / "rongyin_app" / "MainActivity.kt"

    if not manifest.is_file():
        raise SystemExit(f"Expected generated Android manifest at {manifest}")
    if not activity.is_file():
        raise SystemExit(f"Expected generated Kotlin MainActivity at {activity}")

    activity_text = activity.read_text(encoding="utf-8")
    activity_text = re.sub(
        r"import\s+io\.flutter\.embedding\.android\.FlutterActivity",
        "import com.ryanheise.audioservice.AudioServiceActivity",
        activity_text,
    )
    activity_text, replacements = re.subn(
        r"(class\s+MainActivity\s*:\s*)FlutterActivity\s*\(\s*\)",
        r"\1AudioServiceActivity()",
        activity_text,
    )
    if replacements == 0 and not re.search(
        r"class\s+MainActivity\s*:\s*AudioServiceActivity\s*\(\s*\)",
        activity_text,
    ):
        raise SystemExit("Could not configure MainActivity to extend AudioServiceActivity.")
    if "import com.ryanheise.audioservice.AudioServiceActivity" not in activity_text:
        raise SystemExit("Missing AudioServiceActivity import.")
    if re.search(r"class\s+MainActivity\s*:\s*FlutterActivity", activity_text):
        raise SystemExit("MainActivity still extends FlutterActivity.")
    activity.write_text(activity_text, encoding="utf-8")

    text = manifest.read_text(encoding="utf-8")
    if "android.intent.action.TTS_SERVICE" not in text:
        tts_query = """        <intent>
            <action android:name="android.intent.action.TTS_SERVICE" />
        </intent>
"""
        queries_match = re.search(r"<queries\\b[^>]*>", text)
        if queries_match:
            insert_at = queries_match.end()
            text = text[:insert_at] + "\\n" + tts_query + text[insert_at:]
        else:
            queries_block = "    <queries>\\n" + tts_query + "    </queries>\\n"
            text = text.replace("<application", queries_block + "    <application", 1)

    if "xmlns:tools=" not in text:
        text = text.replace(
            'xmlns:android="http://schemas.android.com/apk/res/android"',
            'xmlns:android="http://schemas.android.com/apk/res/android" '
            'xmlns:tools="http://schemas.android.com/tools"',
            1,
        )

    permissions = [
        "android.permission.WAKE_LOCK",
        "android.permission.FOREGROUND_SERVICE",
        "android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK",
    ]
    for permission in permissions:
        marker = f'<uses-permission android:name="{permission}"'
        if marker not in text:
            text = text.replace(
                "<application",
                f'    <uses-permission android:name="{permission}" />' + chr(10) + "    <application",
                1,
            )

    service = """        <service
            android:name="com.ryanheise.audioservice.AudioService"
            android:foregroundServiceType="mediaPlayback"
            android:exported="true"
            tools:ignore="Instantiable">
            <intent-filter>
                <action android:name="android.media.browse.MediaBrowserService" />
            </intent-filter>
        </service>
        <receiver
            android:name="com.ryanheise.audioservice.MediaButtonReceiver"
            android:exported="true"
            tools:ignore="Instantiable">
            <intent-filter>
                <action android:name="android.intent.action.MEDIA_BUTTON" />
            </intent-filter>
        </receiver>
"""
    if "com.ryanheise.audioservice.AudioService" not in text:
        text = text.replace("</application>", service + "    </application>", 1)

    manifest.write_text(text, encoding="utf-8")
    verified = manifest.read_text(encoding="utf-8")
    for permission in permissions:
        if f'android:name="{permission}"' not in verified:
            raise SystemExit(f"Missing Android permission: {permission}")
    if "com.ryanheise.audioservice.AudioService" not in verified:
        raise SystemExit("AudioService registration verification failed")
    if "com.ryanheise.audioservice.MediaButtonReceiver" not in verified:
        raise SystemExit("MediaButtonReceiver registration verification failed")
    if "android.intent.action.TTS_SERVICE" not in verified:
        raise SystemExit("Android text-to-speech service query verification failed")


if __name__ == "__main__":
    configure_android_audio(Path(__file__).resolve().parents[1])
    print("Verified MainActivity inheritance, AudioService, media receiver and permissions.")
