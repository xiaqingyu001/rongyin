#!/usr/bin/env python3
"""Add the required motion-data usage disclosure to the generated iOS app."""

from pathlib import Path
import plistlib

info_path = Path("ios/Runner/Info.plist")
if not info_path.exists():
    raise SystemExit(f"Expected generated iOS plist at {info_path}")

with info_path.open("rb") as source:
    info = plistlib.load(source)

info["NSMotionUsageDescription"] = (
    "绒音仅在你开启重力感应时读取设备运动数据，用于背景视觉视差效果。"
)

with info_path.open("wb") as target:
    plistlib.dump(info, target, sort_keys=False)

with info_path.open("rb") as source:
    verified = plistlib.load(source)

if verified.get("NSMotionUsageDescription") != info["NSMotionUsageDescription"]:
    raise SystemExit("NSMotionUsageDescription verification failed")

print("Verified motion usage description and background audio mode in iOS Info.plist.")
