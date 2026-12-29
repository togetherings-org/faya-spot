#!/usr/bin/env python3
"""Update the recipe to the newest releases of what it installs from our other repositories.

    tools/new-releases.py [--summary FILE]

Changes the default versions in steps/ and settings.example.conf, and adds a line to the CHANGELOG for each. If
faya-spot itself has had a release since its last change, it starts the next version first (VERSION, and a new
section in the CHANGELOG), as CLAUDE.md says. Changes nothing when everything is up to date. --summary writes the
text for a pull request. Run every day by .github/workflows/new-releases.yml, which opens that pull request.

A new resource is one more line in RESOURCES. Needs gh (GitHub's command line), signed in or with GH_TOKEN.
"""
import argparse
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OWNER = "togetherings-org"

# Repository, its name in the CHANGELOG, its step, its setting, and the files the step downloads from a release.
RESOURCES = [
    ("edugame-hub", "The Edugame Hub", "steps/70-edugame-hub.sh", "FAYA_EDUGAME_HUB_VERSION",
     ["SHA256SUMS", "edugame-hub-kolibri-{v}.tar.gz"]),
    ("kolibri-dark-theme", "Kolibri's dark theme", "steps/73-kolibri-dark-theme.sh", "FAYA_KOLIBRI_DARK_THEME_VERSION",
     ["SHA256SUMS", "kolibri_dark_theme-{v}-py3-none-any.whl"]),
    ("bentopdf-offline", "BentoPDF (our offline build)", "steps/82-bentopdf.sh", "FAYA_BENTOPDF_VERSION",
     ["SHA256SUMS", "bentopdf-offline-box-{v}.tar.xz"]),
    ("offline-app-store", "The app store for phones", "steps/83-app-store.sh", "FAYA_APP_STORE_VERSION",
     ["SHA256SUMS", "offline-app-store-{v}.tar"]),
]
VERSION = re.compile(r"[0-9]+\.[0-9]+\.[0-9]+")


def releases(repo):
    """The repository's published releases, without pre-releases: {version: names of its files}."""
    out = subprocess.run(["gh", "api", "repos/%s/%s/releases?per_page=50" % (OWNER, repo)],
                         capture_output=True, text=True, encoding="utf-8", check=True).stdout
    return {r["tag_name"][1:]: [a["name"] for a in r["assets"]] for r in json.loads(out)
            if not r["draft"] and not r["prerelease"] and re.fullmatch("v" + VERSION.pattern, r["tag_name"])}


def number(version):
    return tuple(map(int, version.split(".")))


def read(root, name):
    return (root / name).read_text(encoding="utf-8")


def write(root, name, text):
    (root / name).write_text(text, encoding="utf-8", newline="\n")


def start_next_version(root, published):
    """The version this change belongs to: the next one, if the one in VERSION is already published."""
    version = read(root, "VERSION").strip()
    if version in published:
        major, minor, patch = number(version)
        version = "%d.%d.%d" % (major, minor, patch + 1)
        write(root, "VERSION", version + "\n")
        write(root, "CHANGELOG.md", read(root, "CHANGELOG.md").replace("# Changelog\n", "# Changelog\n\n## %s\n" % version, 1))
    return version


def add_to_changelog(root, version, name, old, new):
    """A line in this version's section. If it already has one for this resource, only its number changes."""
    text = read(root, "CHANGELOG.md")
    heading = "## %s\n" % version
    if heading not in text:
        raise SystemExit("CHANGELOG.md has no section for %s." % version)
    before, rest = text.split(heading, 1)
    end = rest.find("\n## ")
    section, after = (rest, "") if end < 0 else (rest[:end], rest[end:])
    line = re.compile(r"^- %s %s, up from (%s)\.$" % (re.escape(name), re.escape(old), VERSION.pattern), re.M)
    if line.search(section):
        section = line.sub(lambda m: "- %s %s, up from %s." % (name, new, m.group(1)), section)
    else:
        section = section.rstrip("\n") + "\n- %s %s, up from %s.\n" % (name, new, old)
    write(root, "CHANGELOG.md", before + heading + section + after)


def update(root=ROOT, get=releases):
    """Make the changes. Returns [(repository, name, old version, new version)], and what to say about the rest."""
    updated, notes = [], []
    for repo, name, step, setting, files in RESOURCES:
        old = re.search(r"\$\{%s:-(%s)\}" % (setting, VERSION.pattern), read(root, step)).group(1)
        found = get(repo)
        newer = [v for v in found if number(v) > number(old)]
        if not newer:
            continue
        new = max(newer, key=number)
        missing = [f.format(v=new) for f in files if f.format(v=new) not in found[new]]
        if missing:
            notes.append("%s %s is published, but has no %s yet, so it was left out." % (name, new, " or ".join(missing)))
            continue
        for file in (step, "settings.example.conf"):
            lines = read(root, file).split("\n")
            lines = [re.sub(r"(?<![0-9.])%s(?![0-9]|\.[0-9])" % re.escape(old), new, x) if setting in x else x for x in lines]
            write(root, file, "\n".join(lines))
        updated.append((repo, name, old, new))
    if updated:
        version = start_next_version(root, get("faya-spot"))
        for _, name, old, new in updated:
            add_to_changelog(root, version, name, old, new)
    return updated, notes


def summary(updated, notes):
    lines = ["New releases of what the recipe installs:", ""]
    for repo, name, old, new in updated:
        url = "https://github.com/%s/%s" % (OWNER, repo)
        lines.append("- **%s %s**, up from %s: [release notes](%s/releases/tag/v%s), [all changes](%s/compare/v%s...v%s)"
                     % (name, new, old, url, new, url, old, new))
    lines += [""] + notes + [""] * bool(notes) + [
        "## Before merging", "",
        "- [ ] Select **Approve workflows to run** below, so the checks start.",
        "- [ ] Try it on the test Pi: in `~/faya-spot`, run `git fetch`, `git switch new-releases`, and "
        "`git reset --hard origin/new-releases`, then `sudo ./install.sh` twice. The second run changes nothing.", "",
        "The New releases workflow made this, and updates it when there are more releases, so don't add commits here: "
        "it would replace them. If you close it, it stays closed until the next release.", ""]
    return "\n".join(lines)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--summary")
    args = parser.parse_args()
    done, left = update()
    for _, name, old, new in done:
        print("%s: %s to %s" % (name, old, new))
    for note in left:
        print("::warning::" + note)
    if not done:
        print("Nothing to update.")
    elif args.summary:
        Path(args.summary).write_text(summary(done, left), encoding="utf-8")
