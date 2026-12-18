#!/usr/bin/env python3
"""Install the official RongYin icon into freshly generated Android and iOS projects.

Preferred input: app/assets/branding/rongyin_icon.png.
A single uploaded JPG/JPEG in this folder is also accepted and converted to that
PNG filename during the build, so mobile builds do not depend on the upload name.
"""
from pathlib import Path
import json
import re
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
BRANDING = ROOT / "assets" / "branding"
SOURCE = BRANDING / "rongyin_icon.png"

# Accept the user's uploaded JPG when the canonical PNG has not been supplied.
if not SOURCE.is_file():
    candidates = sorted(
        path for pattern in ("*.jpg", "*.jpeg", "*.JPG", "*.JPEG")
        for path in BRANDING.glob(pattern)
        if path.is_file()
    )
    if len(candidates) != 1:
        raise SystemExit(
            "Expected app/assets/branding/rongyin_icon.png, or exactly one "
            "JPG/JPEG image to convert. Found " + str(len(candidates)) + "."
        )
    with Image.open(candidates[0]) as uploaded:
        uploaded.convert("RGBA").save(SOURCE, format="PNG")
    print(f"Converted {candidates[0].name} to {SOURCE.name}.")

if not SOURCE.is_file():
    raise SystemExit(
        "Official RongYin icon conversion failed: "
        "app/assets/branding/rongyin_icon.png was not created."
    )

image = Image.open(SOURCE).convert("RGBA")
if image.width != image.height:
    raise SystemExit(f"RongYin app icon must be square; got {image.width}x{image.height}.")
if image.width < 512:
    raise SystemExit(f"RongYin master icon must be at least 512x512; got {image.width}x{image.height}.")

# Android legacy launcher icons plus Android 8+ adaptive icon.
# Keep the complete approved artwork inside Android's adaptive-icon safe zone.
android_res = ROOT / "android" / "app" / "src" / "main" / "res"
for density, size in {
    "mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192
}.items():
    folder = android_res / f"mipmap-{density}"
    folder.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.Resampling.LANCZOS).save(folder / "ic_launcher.png")

foreground = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
safe_size = 280  # 64.8% of the 432px canvas; stays inside the 66% mask-safe area.
safe = image.resize((safe_size, safe_size), Image.Resampling.LANCZOS)
foreground.alpha_composite(
    safe, ((432 - safe_size) // 2, (432 - safe_size) // 2)
)
drawable = android_res / "drawable"
drawable.mkdir(parents=True, exist_ok=True)
foreground.save(drawable / "ic_launcher_foreground.png")

adaptive = android_res / "mipmap-anydpi-v26"
adaptive.mkdir(parents=True, exist_ok=True)
(adaptive / "ic_launcher.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@color/ic_launcher_background" />\n'
    '    <foreground android:drawable="@drawable/ic_launcher_foreground" />\n'
    '</adaptive-icon>\n',
    encoding="utf-8",
)
values = android_res / "values"
values.mkdir(parents=True, exist_ok=True)
(values / "ic_launcher_background.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<resources><color name="ic_launcher_background">#10082A</color></resources>\n',
    encoding="utf-8",
)
manifest = ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
if manifest.exists():
    manifest_text = manifest.read_text(encoding="utf-8")
    application = re.search(r"<application\b[^>]*>", manifest_text, flags=re.DOTALL)
    if application is None:
        raise SystemExit("AndroidManifest.xml has no application element.")
    application_tag = application.group(0)

    def set_android_attribute(tag, name, value):
        pattern = rf'\s+android:{name}="[^"]*"'
        replacement = f' android:{name}="{value}"'
        if re.search(pattern, tag):
            return re.sub(pattern, replacement, tag, count=1)
        return tag[:-1] + replacement + ">"

    application_tag = set_android_attribute(
        application_tag, "label", "绒音"
    )
    application_tag = set_android_attribute(
        application_tag, "icon", "@mipmap/ic_launcher"
    )
    manifest_text = (
        manifest_text[:application.start()]
        + application_tag
        + manifest_text[application.end():]
    )
    manifest.write_text(manifest_text, encoding="utf-8")
    print("Set Android launcher label to 绒音 and icon to @mipmap/ic_launcher.")
else:
    print("AndroidManifest.xml is absent; skipping Android manifest metadata for this iOS-only build.")

# iOS universal AppIcon asset catalog.
app_icon = ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
app_icon.mkdir(parents=True, exist_ok=True)
for child in app_icon.iterdir():
    if child.is_file():
        child.unlink()
entries = []
for points, scale in [
    (20, 2), (20, 3), (29, 2), (29, 3), (40, 2), (40, 3),
    (60, 2), (60, 3), (76, 1), (76, 2), (83.5, 2), (1024, 1)
]:
    pixels = round(points * scale)
    filename = f"Icon-{str(points).replace('.', '_')}pt@{scale}x.png"
    image.resize((pixels, pixels), Image.Resampling.LANCZOS).save(app_icon / filename)
    entry = {
        "filename": filename, "idiom": "universal",
        "platform": "ios", "size": f"{points}x{points}", "scale": f"{scale}x"
    }
    if points == 1024:
        entry = {"filename": filename, "idiom": "ios-marketing", "size": "1024x1024"}
    entries.append(entry)
(app_icon / "Contents.json").write_text(
    json.dumps({"images": entries, "info": {"author": "xcode", "version": 1}},
               ensure_ascii=False, indent=2) + "\n",
    encoding="utf-8",
)
print("Installed the official RongYin icon into Android and iOS native resources.")
