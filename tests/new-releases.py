#!/usr/bin/env python3
"""Checks tools/new-releases.py on a copy of the recipe, with made-up releases. Run by GitHub's checks."""
import importlib.util
import re
import shutil
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("new_releases", ROOT / "tools/new-releases.py")
tool = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tool)


def files(repo, version):
    return [f.format(v=version) for r in tool.RESOURCES if r[0] == repo for f in r[4]]


class NewReleases(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root)
        (self.root / "steps").mkdir()
        for name in ["settings.example.conf"] + [r[2] for r in tool.RESOURCES]:
            shutil.copy(ROOT / name, self.root / name)
        self.write("VERSION", "1.2.3\n")
        self.write("CHANGELOG.md", "# Changelog\n\n## 1.2.3\n\n- Something.\n\n## 1.2.2\n\n- Older.\n")
        # Every resource starts with the version the recipe has now.
        self.releases = {"faya-spot": {"1.2.2": []}}
        self.now = {}
        for repo, _, step, setting, _ in tool.RESOURCES:
            self.now[repo] = re.search(setting + r":-([0-9.]+)\}", self.read(step)).group(1)
            self.releases[repo] = {self.now[repo]: files(repo, self.now[repo])}

    def read(self, name):
        return (self.root / name).read_text(encoding="utf-8")

    def write(self, name, text):
        (self.root / name).write_text(text, encoding="utf-8", newline="\n")

    def publish(self, repo, version):
        self.releases[repo][version] = files(repo, version)

    def update(self):
        return tool.update(self.root, self.releases.get)

    def test_nothing_new_changes_nothing(self):
        before = {p: p.read_bytes() for p in self.root.rglob("*") if p.is_file()}
        self.assertEqual(self.update(), ([], []))
        self.assertEqual(before, {p: p.read_bytes() for p in self.root.rglob("*") if p.is_file()})

    def test_every_resource_is_updated_everywhere(self):
        for repo in self.now:
            self.publish(repo, "9.9.0")
            self.publish(repo, "9.10.0")  # newer than 9.9.0, though not in alphabetical order
        updated, _ = self.update()
        self.assertEqual([u[3] for u in updated], ["9.10.0"] * len(tool.RESOURCES))
        for repo, name, step, setting, _ in tool.RESOURCES:
            self.assertIn("${%s:-9.10.0}" % setting, self.read(step))
            self.assertIn("(a release, 9.10.0 if unset)", self.read(step))
            self.assertIn("#%s=9.10.0\n" % setting, self.read("settings.example.conf"))
            self.assertIn("- %s 9.10.0, up from %s.\n" % (name, self.now[repo]), self.read("CHANGELOG.md"))
        self.assertEqual(self.read("VERSION"), "1.2.3\n")
        self.assertEqual(self.update(), ([], []))
        self.assertIn("9.10.0", tool.summary(updated, []))

    def test_a_second_release_changes_the_same_line(self):
        self.publish("edugame-hub", "9.0.0")
        self.update()
        self.publish("edugame-hub", "9.0.1")
        self.update()
        self.assertEqual(self.read("CHANGELOG.md"),
                         "# Changelog\n\n## 1.2.3\n\n- Something.\n- The Edugame Hub 9.0.1, up from %s.\n\n## 1.2.2\n\n- Older.\n"
                         % self.now["edugame-hub"])

    def test_after_our_own_release_the_next_version_starts(self):
        self.releases["faya-spot"]["1.2.3"] = []
        self.publish("bentopdf-offline", "9.0.0")
        self.update()
        self.assertEqual(self.read("VERSION"), "1.2.4\n")
        self.assertTrue(self.read("CHANGELOG.md").startswith(
            "# Changelog\n\n## 1.2.4\n\n- BentoPDF (our offline build) 9.0.0, up from %s.\n\n## 1.2.3\n" % self.now["bentopdf-offline"]))

    def test_a_release_without_its_files_waits(self):
        self.releases["kolibri-dark-theme"]["9.0.0"] = ["SHA256SUMS"]
        updated, notes = self.update()
        self.assertEqual(updated, [])
        self.assertIn("kolibri_dark_theme-9.0.0-py3-none-any.whl", notes[0])


if __name__ == "__main__":
    unittest.main()
