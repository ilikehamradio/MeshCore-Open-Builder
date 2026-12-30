#!/usr/bin/env python3
"""Plan immutable builder releases and verify their platform update feeds."""

import argparse
import hashlib
import json
import re
from pathlib import Path

# Previous APKs used upstream's small versionCode (32 for 99.0.6).
# Reserve a separate, monotonically increasing range for builder APKs.
ANDROID_CODE_BASE = 1_000_000
ANDROID_CODE_MAX = 2_100_000_000


def release_version(pubspec: str, run: int) -> tuple[str, int]:
    match = re.search(r"^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$", pubspec, re.M)
    if not match:
        raise ValueError("Expected a numeric upstream version and build number")
    code = ANDROID_CODE_BASE + run
    if run < 1 or code > ANDROID_CODE_MAX:
        raise ValueError("Builder run number outside Android versionCode range")
    if int(match[2]) >= code:
        raise ValueError("Upstream versionCode exceeds builder range; review migration")
    return f"{match[1]}.{run}", code


def asset_names(version: str) -> dict[str, str]:
    return {
        "android-update.json": f"MeshcoreOpen-{version}-arm64-v8a.apk",
        "linux-update.json": "MeshcoreOpen-x86_64.AppImage",
        "windows-update.json": f"MeshcoreOpen-{version}-windows-x64-setup.exe",
    }


def required_assets(version: str) -> set[str]:
    names = asset_names(version)
    return set(names) | set(names.values()) | {"MeshcoreOpen-x86_64.AppImage.zsync"}


def release_metadata(release: dict) -> dict[str, str]:
    return dict(re.findall(
        r"^(Builder-Run|Builder-Commit|Upstream-Tag): ([^\r\n]+)$",
        release.get("body") or "", re.M,
    ))


def should_build(latest: dict, event: str, upstream_tag: str, commit: str, run: int) -> bool:
    meta = release_metadata(latest)
    last_run = int(meta.get("Builder-Run", "0"))
    if last_run >= run:
        return False  # old reruns must not replace a newer published build
    if event != "schedule":
        return True
    if meta.get("Upstream-Tag") != upstream_tag or meta.get("Builder-Commit") != commit:
        return True
    names = {asset["name"] for asset in latest.get("assets", [])}
    return not required_assets(latest["tag_name"]).issubset(names)


def verify_feeds(dist: Path, repo: str, version: str, run: int) -> None:
    expected = required_assets(version)
    if {p.name for p in dist.iterdir()} != expected:
        raise ValueError("Missing, duplicate, or unexpected release assets")
    for feed_name, filename in asset_names(version).items():
        feed = json.loads((dist / feed_name).read_text(encoding="utf-8"))
        if (feed.get("build"), feed.get("version"), feed.get("tag"), feed.get("url")) != (
            run, version, version,
            f"https://github.com/{repo}/releases/download/{version}/{filename}",
        ):
            raise ValueError(f"Incorrect release identity in {feed_name}")
        with (dist / filename).open("rb") as f:
            digest = hashlib.file_digest(f, "sha256").hexdigest()
        if digest != feed.get("sha256"):
            raise ValueError(f"Checksum mismatch in {feed_name}")


def main() -> None:
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    plan = sub.add_parser("plan")
    plan.add_argument("--pubspec", type=Path, required=True)
    plan.add_argument("--latest", type=Path, required=True)
    plan.add_argument("--upstream-tag", required=True)
    plan.add_argument("--commit", required=True)
    plan.add_argument("--run", type=int, required=True)
    plan.add_argument("--event", required=True)
    verify = sub.add_parser("verify")
    verify.add_argument("--dist", type=Path, required=True)
    verify.add_argument("--repo", required=True)
    verify.add_argument("--version", required=True)
    verify.add_argument("--run", type=int, required=True)
    args = parser.parse_args()
    if args.command == "plan":
        version, code = release_version(args.pubspec.read_text(), args.run)
        latest = json.loads(args.latest.read_text())
        needed = should_build(latest, args.event, args.upstream_tag, args.commit, args.run)
        print(f"release_version={version}")
        print(f"android_code={code}")
        print(f"need_build={str(needed).lower()}")
    else:
        verify_feeds(args.dist, args.repo, args.version, args.run)


if __name__ == "__main__":
    main()
