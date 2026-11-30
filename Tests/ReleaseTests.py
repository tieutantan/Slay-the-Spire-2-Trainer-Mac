import os
import plistlib
import runpy
import subprocess
import unittest
from contextlib import ExitStack
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch
from zipfile import ZipFile


release = runpy.run_path(str(Path(__file__).resolve().parents[1] / ".github/scripts/release.py"))


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        directory = TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.addCleanup(os.chdir, Path.cwd())
        os.chdir(directory.name)
        mocks = ExitStack()
        self.addCleanup(mocks.close)
        mocks.enter_context(patch.dict(os.environ, GITHUB_REPOSITORY="owner/trainer", GITHUB_SHA="new-commit"))
        self.output = mocks.enter_context(patch.object(subprocess, "check_output"))
        self.publish = mocks.enter_context(patch.object(subprocess, "run"))
        self.output.side_effect = ["v1.3.2\n", ""]
        self.write_zip("1.3.10")

    def write_zip(self, version):
        archive_path = Path(release["ARCHIVE"])
        archive_path.parent.mkdir(parents=True, exist_ok=True)
        with ZipFile(archive_path, "w") as archive:
            archive.writestr(release["INFO_PLIST"], plistlib.dumps({"CFBundleShortVersionString": version}))

    def test_publishes_new_version_from_zip(self):
        release["main"]()
        self.publish.assert_called_once_with([
            "gh", "release", "create", "v1.3.10", "docs/Slay-the-Spire-2-Trainer-Mac.zip",
            "--repo", "owner/trainer", "--target", "new-commit",
            "--title", "Trainer v1.3.10", "--generate-notes", "--latest",
        ], check=True)

    def test_skips_published_or_older_versions(self):
        for version in ("1.3.2", "1.2.9"):
            with self.subTest(version=version):
                self.output.side_effect = ["v1.3.2\n"]
                self.write_zip(version)
                release["main"]()
                self.publish.assert_not_called()

    def test_rejects_an_invalid_zip_version(self):
        for version in ("1.3", "1.03.4", 136):
            with self.subTest(version=version):
                self.write_zip(version)
                with self.assertRaisesRegex(SystemExit, r"Expected an X\.Y\.Z version"):
                    release["main"]()
        self.output.assert_not_called()
        self.publish.assert_not_called()

    def test_rejects_a_tag_that_points_to_another_commit(self):
        self.output.side_effect = ["v1.3.2\n", "other-commit\trefs/tags/v1.3.10\n"]
        with self.assertRaisesRegex(SystemExit, "points to a different commit"):
            release["main"]()
        self.publish.assert_not_called()

    def test_propagates_an_api_error(self):
        self.output.side_effect = subprocess.CalledProcessError(1, "gh api")
        with self.assertRaises(subprocess.CalledProcessError):
            release["main"]()
        self.publish.assert_not_called()


if __name__ == "__main__":
    unittest.main()
