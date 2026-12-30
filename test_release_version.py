import hashlib
import json
import tempfile
import unittest
from pathlib import Path

from release_version import asset_names, release_version, required_assets, should_build, verify_feeds


class ReleaseVersionTests(unittest.TestCase):
    def test_revisions_increase_independently_of_upstream(self):
        self.assertEqual(release_version("version: 99.0.6+32\n", 77), ("99.0.6.77", 1000077))
        self.assertEqual(release_version("version: 99.0.6+32\n", 78), ("99.0.6.78", 1000078))
        self.assertEqual(release_version("version: 99.0.7+1\n", 79), ("99.0.7.79", 1000079))
        with self.assertRaises(ValueError):
            release_version("version: 99.0.6+32\n", 0)

    def test_schedule_rebuilds_for_new_upstream_or_builder_or_missing_assets(self):
        latest = {
            "tag_name": "99.0.6.77",
            "body": "Builder-Run: 77\nBuilder-Commit: abc\nUpstream-Tag: BETA-99.0.6\n",
            "assets": [{"name": name} for name in required_assets("99.0.6.77")],
        }
        self.assertFalse(should_build(latest, "schedule", "BETA-99.0.6", "abc", 78))
        self.assertTrue(should_build(latest, "schedule", "BETA-99.0.7", "abc", 78))
        self.assertTrue(should_build(latest, "schedule", "BETA-99.0.6", "def", 78))
        self.assertTrue(should_build(latest, "push", "BETA-99.0.6", "abc", 78))
        self.assertFalse(should_build(latest, "push", "BETA-99.0.6", "abc", 77))
        latest["assets"].pop()
        self.assertTrue(should_build(latest, "schedule", "BETA-99.0.6", "abc", 78))
        self.assertTrue(should_build({"tag_name": "BETA-99.0.6"}, "schedule", "BETA-99.0.6", "abc", 78))

    def test_feed_validation_rejects_wrong_release_and_checksum(self):
        version, repo, run = "99.0.6.77", "owner/repo", 77
        with tempfile.TemporaryDirectory() as directory:
            dist = Path(directory)
            for feed, asset in asset_names(version).items():
                (dist / asset).write_bytes(b"artifact")
                (dist / feed).write_text(json.dumps({
                    "build": run, "version": version, "tag": version,
                    "url": f"https://github.com/{repo}/releases/download/{version}/{asset}",
                    "sha256": hashlib.sha256(b"artifact").hexdigest(),
                }))
            (dist / "MeshcoreOpen-x86_64.AppImage.zsync").touch()
            verify_feeds(dist, repo, version, run)
            (dist / asset_names(version)["android-update.json"]).write_bytes(b"broken")
            with self.assertRaises(ValueError):
                verify_feeds(dist, repo, version, run)
            (dist / asset_names(version)["android-update.json"]).write_bytes(b"artifact")
            feed = dist / "android-update.json"
            data = json.loads(feed.read_text())
            data["tag"] = "BETA-99.0.6"
            feed.write_text(json.dumps(data))
            with self.assertRaises(ValueError):
                verify_feeds(dist, repo, version, run)


if __name__ == "__main__":
    unittest.main()
