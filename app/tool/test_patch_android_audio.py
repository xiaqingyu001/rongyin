import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

from patch_android_audio import configure_android_audio


class PatchAndroidAudioTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()

    def tearDown(self) -> None:
        self.temp.cleanup()

    def make_project(self, activity_source: str) -> Path:
        root = Path(self.temp.name)
        manifest = root / "android/app/src/main/AndroidManifest.xml"
        activity = root / "android/app/src/main/kotlin/com/rongyin/rongyin_app/MainActivity.kt"
        manifest.parent.mkdir(parents=True)
        activity.parent.mkdir(parents=True)
        manifest.write_text(
            '<manifest xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <application android:label="RongYin">\n'
            '    </application>\n'
            '</manifest>\n',
            encoding="utf-8",
        )
        activity.write_text(activity_source, encoding="utf-8")
        return root

    def test_handles_flutter_generated_kotlin_without_space_after_colon(self) -> None:
        root = self.make_project(
            "package com.rongyin.rongyin_app\n"
            "import io.flutter.embedding.android.FlutterActivity\n"
            "class MainActivity: FlutterActivity()\n"
        )
        configure_android_audio(root)
        activity = (root / "android/app/src/main/kotlin/com/rongyin/rongyin_app/MainActivity.kt").read_text()
        self.assertIn("import com.ryanheise.audioservice.AudioServiceActivity", activity)
        self.assertRegex(activity, r"class MainActivity:\s*AudioServiceActivity\(\)")
        self.assertNotIn("FlutterActivity", activity)

    def test_is_idempotent_and_registers_media_service_once(self) -> None:
        root = self.make_project(
            "package com.rongyin.rongyin_app\n"
            "import io.flutter.embedding.android.FlutterActivity\n"
            "class MainActivity : FlutterActivity()\n"
        )
        configure_android_audio(root)
        configure_android_audio(root)
        manifest = (root / "android/app/src/main/AndroidManifest.xml").read_text()
        self.assertEqual(manifest.count("com.ryanheise.audioservice.AudioService"), 1)
        self.assertEqual(manifest.count("com.ryanheise.audioservice.MediaButtonReceiver"), 1)
        self.assertIn("android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK", manifest)
        self.assertEqual(manifest.count("android.intent.action.TTS_SERVICE"), 1)
        self.assertIn("<queries>", manifest)
        ET.fromstring(manifest)

    def test_rejects_activity_that_did_not_get_audio_service_base_class(self) -> None:
        root = self.make_project(
            "package com.rongyin.rongyin_app\n"
            "class MainActivity: SomeOtherActivity()\n"
        )
        with self.assertRaises(SystemExit):
            configure_android_audio(root)


if __name__ == "__main__":
    unittest.main()
