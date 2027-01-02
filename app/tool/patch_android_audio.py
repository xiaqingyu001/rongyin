#!/usr/bin/env python3
"""Configure and verify Android components required by just_audio_background."""

from pathlib import Path
import re
import shutil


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


def configure_android_splash(root: Path) -> None:
    """Install a branded native launch background before Flutter renders."""
    resources = root / "android" / "app" / "src" / "main" / "res"
    artwork = root / "assets" / "branding" / "file_00000000233082a7ad987bb6db97ae5e.png"
    if not artwork.is_file():
        raise SystemExit(f"Expected RongYin splash artwork at {artwork}")

    drawable_nodpi = resources / "drawable-nodpi"
    drawable_nodpi.mkdir(parents=True, exist_ok=True)
    shutil.copy2(artwork, drawable_nodpi / "rongyin_splash.png")

    drawable = resources / "drawable"
    drawable.mkdir(parents=True, exist_ok=True)
    (drawable / "launch_background.xml").write_text(
        """<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="#080B2B" />
    <item>
        <bitmap android:src="@drawable/rongyin_splash" android:gravity="center" />
    </item>
</layer-list>
""",
        encoding="utf-8",
    )

    # Android 12+ uses the system splash API. Match its background to the
    # branded Flutter splash so the hand-off never flashes a white window.
    values_v31 = resources / "values-v31"
    values_v31.mkdir(parents=True, exist_ok=True)
    (values_v31 / "styles.xml").write_text(
        """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="LaunchTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowBackground">#080B2B</item>
        <item name="android:windowSplashScreenBackground">#080B2B</item>
    </style>
    <style name="NormalTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowBackground">#080B2B</item>
    </style>
</resources>
""",
        encoding="utf-8",
    )



if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1]
    configure_android_audio(root)
    configure_android_splash(root)
    print("Verified Android audio integration and branded native splash resources.")
