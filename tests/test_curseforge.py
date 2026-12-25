import json
from pathlib import Path
import tempfile
import unittest
import zipfile
from scripts.curseforge import get_metadata, multipart, PROJECT_ID, TOC


class CurseForgeTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.archive = Path(self.temp.name) / "RequiresLevelX-12.1.7.zip"
        self.release = {"tagName": "12.1.7", "isDraft": False, "isPrerelease": False, "body": "## Notes"}
        self.versions = [{"name": "12.1.7", "id": 789}, {"name": "12.1.5", "id": 123}]
        self.write_toc("## Interface: 120107\n## Version: 12.1.7\n")

    def tearDown(self):
        self.temp.cleanup()

    def write_toc(self, text):
        with zipfile.ZipFile(self.archive, "w") as archive:
            archive.writestr(TOC, text)

    def metadata(self):
        return get_metadata(self.archive, self.release, "12.1.7", self.versions)

    def test_exact_release(self):
        metadata = self.metadata()
        self.assertEqual(PROJECT_ID, 503615)
        self.assertEqual(metadata["displayName"], "12.1.7")
        self.assertEqual(metadata["gameVersions"], [789])
        self.assertEqual(metadata["releaseType"], "release")
        self.assertEqual(metadata["changelog"], "## Notes")
        self.assertFalse(metadata["isMarkedForManualRelease"])

    def test_multiple_interface_versions(self):
        self.write_toc("## Interface: 120107, 120105\n## Version: 12.1.7\n")
        self.assertEqual(self.metadata()["gameVersions"], [123, 789])

    def test_reject_prerelease(self):
        self.release["isPrerelease"] = True
        with self.assertRaises(ValueError):
            self.metadata()

    def test_reject_draft(self):
        self.release["isDraft"] = True
        with self.assertRaises(ValueError):
            self.metadata()

    def test_reject_toc_mismatch(self):
        self.write_toc("## Interface: 120107\n## Version: 12.1.6\n")
        with self.assertRaises(ValueError):
            self.metadata()

    def test_missing_compatibility(self):
        self.versions = []
        with self.assertRaises(ValueError):
            self.metadata()

    def test_ambiguous_compatibility(self):
        self.versions.append({"name": "12.1.7", "id": 999})
        with self.assertRaises(ValueError):
            self.metadata()

    def test_multipart(self):
        body, content_type = multipart(self.archive, self.metadata())
        self.assertIn(b'name="metadata"', body)
        self.assertIn(b'filename="RequiresLevelX-12.1.7.zip"', body)
        self.assertIn(self.archive.read_bytes(), body)
        self.assertIn(json.dumps(self.metadata()).encode(), body)
        self.assertTrue(content_type.startswith("multipart/form-data; boundary="))


if __name__ == "__main__":
    unittest.main()
