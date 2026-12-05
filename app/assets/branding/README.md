# Official RongYin app icon

Place the approved square 512x512 PNG artwork at:

`app/assets/branding/rongyin_icon.png`

The Android and iOS CI jobs run `tool/install_platform_icons.py` after generating their native Flutter projects. That script creates Android density/adaptive launcher resources and the iOS AppIcon asset catalog from this single master image.

Keep the artwork unchanged; platform-specific outputs are resized from the same source.
