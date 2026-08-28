#!/usr/bin/env python3
"""Add every WishHUD Swift source to the PlayTools target exactly once."""

from pathlib import Path

from pbxproj import XcodeProject


ROOT = Path(__file__).resolve().parents[1]
PROJECT_PATH = ROOT / "PlayTools.xcodeproj" / "project.pbxproj"
SOURCE_ROOT = ROOT / "PlayTools" / "WishHUD"


def main() -> None:
    project = XcodeProject.load(str(PROJECT_PATH))
    target = project.get_target_by_name("PlayTools")
    if target is None:
        raise RuntimeError("Expected exactly one PlayTools target")

    playtools_groups = project.get_groups_by_name("PlayTools")
    if not playtools_groups:
        raise RuntimeError("PlayTools source group was not found")
    wishhud_group = project.get_or_create_group(
        "WishHUD",
        path="WishHUD",
        parent=playtools_groups[0],
    )

    sources = sorted(SOURCE_ROOT.rglob("*.swift"))
    if not sources:
        raise RuntimeError("No WishHUD Swift sources were found")

    for source in sources:
        relative = source.relative_to(ROOT).as_posix()
        if project.get_files_by_path(relative):
            continue
        project.add_file(
            relative,
            parent=wishhud_group,
            target_name="PlayTools",
        )

    project.save()


if __name__ == "__main__":
    main()

