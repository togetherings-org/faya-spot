#!/usr/bin/env python3
"""Unpack a build of the offline app store (plans#27) into an empty folder. Run by steps/83-app-store.sh.

    unpack-app-store.py ARCHIVE FOLDER LABEL

FOLDER gets app-store/ (the page), fdroid/ (the mirror), and nginx.conf, and FOLDER/.faya-spot/installed says LABEL. It
stops with a message, and exits 1, when the archive isn't whole or isn't a build of the store: every app must be the file its
list says, and F-Droid's lists must be the ones that F-Droid's signed file names.
"""
import gzip
import hashlib
import json
import os
import shutil
import sys
import tarfile
import zipfile
import zlib

archive, folder, label = sys.argv[1:4]
name = os.path.basename(archive)
unpacked = os.path.join(folder, ".unpacked")


def stop(why):
    sys.exit("%s isn't a build of the offline app store: %s." % (name, why))


def check(path, sha256, opener=open):
    digest = hashlib.sha256()
    with opener(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            digest.update(block)
    if digest.hexdigest() != sha256:
        stop("%s isn't the file in its list" % os.path.basename(path))


try:
    with tarfile.open(archive, "r:") as tar:
        tar.extractall(unpacked, filter="data")
    tops = os.listdir(unpacked)
    if len(tops) != 1:
        stop("it should hold one folder")
    top = os.path.join(unpacked, tops[0])
    repo = os.path.join(top, "fdroid/repo")
    with open(os.path.join(top, "app-store/apps.json"), encoding="utf-8") as f:
        listed = json.load(f)
    if listed["kind"] != "offline-app-store":
        stop("it's something else")
    for app in listed["apps"]:
        for file in app["files"]:
            check(os.path.join(repo, file["name"]), file["sha256"])
    with zipfile.ZipFile(os.path.join(repo, "entry.jar")) as jar:
        entry = json.loads(jar.read("entry.json"))
    for file in [entry["index"], *entry["diffs"].values()]:
        check(os.path.join(repo, file["name"].lstrip("/") + ".gz"), file["sha256"], gzip.open)
    for wanted in ("nginx.conf", "app-store/index.html"):
        if not os.path.isfile(os.path.join(top, wanted)):
            stop("it has no " + wanted)
except (tarfile.TarError, zipfile.BadZipFile, zlib.error, EOFError, OSError, KeyError, TypeError, ValueError) as error:
    stop("it's damaged, or part of it is missing (%s)" % error)

for item in ("app-store", "fdroid", "nginx.conf"):
    shutil.move(os.path.join(top, item), folder)
shutil.rmtree(unpacked)
os.mkdir(os.path.join(folder, ".faya-spot"))
with open(os.path.join(folder, ".faya-spot/installed"), "w", encoding="utf-8") as f:
    f.write(label + "\n")
# nginx reads the files as another user.
for path, _, files in os.walk(folder):
    os.chmod(path, 0o755)
    for file in files:
        os.chmod(os.path.join(path, file), 0o644)
