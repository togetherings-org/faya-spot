#!/usr/bin/env python3
"""The phone apps on the box (docs/app-store.md). Run by steps/83-app-store.sh.

    app-store.py unpack ARCHIVE FOLDER LABEL   unpack a release into the empty FOLDER: FOLDER/installed says LABEL, and
                                               FOLDER/site has what nginx serves:
                                               apps/apps.json   the apps
                                               fdroid/repo/     F-Droid's list, whole, and the files for our apps
    app-store.py page FOLDER                   print the page for the apps in FOLDER/site

unpack stops with a message, and exits 1, when the archive isn't whole: every app must be the file its list says, and
F-Droid's list and what it names must match entry.jar, which F-Droid signed. (Phones check that signature themselves.)
"""
import gzip
import hashlib
import html
import json
import os
import re
import shutil
import sys
import tarfile
import zipfile

ANDROID = {21: "5", 22: "5.1", 23: "6", 24: "7", 25: "7.1", 26: "8", 27: "8.1", 28: "9", 29: "10", 30: "11", 31: "12",
           32: "12", 33: "13", 34: "14", 35: "15", 36: "16"}


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def read_list(site):
    with open(os.path.join(site, "apps/apps.json"), encoding="utf-8") as f:
        return json.load(f)


def unpack(archive, folder, label):
    name = os.path.basename(archive)
    unpacked = os.path.join(folder, ".unpacked")
    top = os.path.join(unpacked, "app-store")
    site = os.path.join(folder, "site")
    repo = os.path.join(site, "fdroid/repo")

    def stop(why):
        sys.exit("%s isn't a set of phone apps for the box: %s." % (name, why))

    try:
        with tarfile.open(archive, "r:") as tar:
            tar.extractall(unpacked, filter="data")
    except (tarfile.TarError, EOFError, ValueError) as error:
        stop("it's damaged, or not a .tar file (%s)" % error)
    except OSError as error:
        sys.exit("Couldn't unpack %s: %s" % (name, error))
    try:
        os.makedirs(os.path.join(site, "fdroid"))
        os.mkdir(os.path.join(site, "apps"))
        os.rename(os.path.join(top, "apps.json"), os.path.join(site, "apps/apps.json"))
        os.rename(os.path.join(top, "repo"), repo)
        listed = read_list(site)
        if listed["kind"] != "faya-spot-apps":
            stop("it's something else")
        known = {"entry.jar"}
        with zipfile.ZipFile(os.path.join(repo, "entry.jar")) as jar:
            entry = json.loads(jar.read("entry.json"))
        for file in [entry["index"], *entry["diffs"].values()]:
            part = file["name"].lstrip("/")
            if not re.fullmatch(r"index-v2\.json|diff/[0-9]+\.json", part):
                stop("%r isn't a name for a list" % part)
            # nginx sends the small one to phones, which all take it, and the whole one to anything else.
            path = os.path.join(repo, part)
            with gzip.open(path + ".gz") as small, open(path, "wb") as f:
                shutil.copyfileobj(small, f)
            if sha256(path) != file["sha256"]:
                stop("%s isn't the one F-Droid signed" % part)
            known |= {part, part + ".gz"}
        for app in listed["apps"]:
            for file in app["files"]:
                if not re.fullmatch(r"[A-Za-z0-9._-]+\.apk", file["name"]):
                    stop("%r isn't a name for an app" % file["name"])
                if sha256(os.path.join(repo, file["name"])) != file["sha256"]:
                    stop("%s isn't the file in its list" % file["name"])
                known.add(file["name"])
            if app["picture"]:
                known.add(app["picture"])
        found = {os.path.relpath(os.path.join(path, f), repo) for path, _, files in os.walk(repo) for f in files}
        if found != known:
            stop("its files aren't the ones in its list")
        page(site)  # so a list the page can't show stops here, not later
    except (OSError, KeyError, IndexError, TypeError, ValueError, zipfile.BadZipFile) as error:
        stop("part of it is missing or can't be read (%s)" % error)

    shutil.rmtree(unpacked)
    with open(os.path.join(folder, "installed"), "w", encoding="utf-8") as f:
        f.write(label + "\n")
    # nginx reads the files as another user.
    for path, _, files in os.walk(folder):
        os.chmod(path, 0o755)
        for file in files:
            os.chmod(os.path.join(path, file), 0o644)


def page(site):
    esc, cards = html.escape, []
    for app in read_list(site)["apps"]:
        first = app["files"][0]
        buttons = "".join('<a class="%s" href="/fdroid/repo/%s">%s <span>(%d MB)</span></a>' % (
            "other" if number else "go", esc(file["name"]), esc(file["label"] or "Download"),
            max(1, round(file["size"] / 1e6))) for number, file in enumerate(app["files"]))
        needs = ANDROID.get(first["min_sdk"])
        cards.append('<li id="%s">%s<div><h3>%s</h3><p>%s</p><p class="small">%sVersion %s.%s</p>%s</div></li>' % (
            esc(app["id"]),
            '<img src="/fdroid/repo/%s" alt="" width="56" height="56">' % esc(app["picture"]) if app["picture"] else "",
            esc(app["title"]), esc(app["what"]), "For Android %s and newer. " % needs if needs else "", esc(first["version"]),
            ' <a href="%s">Source code</a> (needs the internet).' % esc(app["source"]) if app["source"] else "", buttons))
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "app-store-page.html"), encoding="utf-8") as f:
        return f.read().replace("{{APPS}}", "\n".join(cards))


if __name__ == "__main__":
    if len(sys.argv) == 5 and sys.argv[1] == "unpack":
        unpack(*sys.argv[2:])
    elif len(sys.argv) == 3 and sys.argv[1] == "page":
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stdout.write(page(os.path.join(sys.argv[2], "site")))
    else:
        sys.exit(__doc__)
