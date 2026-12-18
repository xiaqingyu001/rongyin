#!/usr/bin/env python3
"""Apply RongYin's iOS display metadata to the freshly generated Flutter project."""

from pathlib import Path
import plistlib

ROOT = Path(__file__).resolve().parents[1]
INFO_PLIST = ROOT / "ios" / "Runner" / "Info.plist"


def patch_info_plist() -> None:
    if not INFO_PLIST.is_file():
        raise SystemExit(f"Expected generated iOS Info.plist at {INFO_PLIST}")

    with INFO_PLIST.open("rb") as source:
        metadata = plistlib.load(source)

    metadata["CFBundleDisplayName"] = "绒音"
    metadata["CFBundleName"] = "绒音"

    with INFO_PLIST.open("wb") as destination:
        plistlib.dump(metadata, destination, sort_keys=False)

    with INFO_PLIST.open("rb") as source:
        verified = plistlib.load(source)
    if verified.get("CFBundleDisplayName") != "绒音":
        raise SystemExit("Failed to set iOS display name.")
    if verified.get("CFBundleName") != "绒音":
        raise SystemExit("Failed to set iOS bundle name.")


if __name__ == "__main__":
    patch_info_plist()
    print("Configured and verified the iOS display name: 绒音.")
