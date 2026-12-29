#!/usr/bin/env python3
"""Unpack an app store for phones (docs/app-store.md) into an empty folder. Run by steps/83-app-store.sh.

    unpack-app-store.py ARCHIVE FOLDER LABEL

FOLDER gets page/ and repo/, and FOLDER/.faya-spot/installed says LABEL. It stops with a message, and exits 1, when
the archive isn't whole or isn't an app store: every app must be the file the signed list says it is.
"""
import hashlib
import json
import os
import shutil
import sys
import tarfile
import zipfile

archive, folder, label = sys.argv[1:4]
name = os.path.basename(archive)
unpacked = os.path.join(folder, ".unpacked")


def stop(why):
    sys.exit("%s isn't an app store for the box: %s." % (name, why))


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


try:
    with tarfile.open(archive, "r:") as tar:
        tar.extractall(unpacked, filter="data")
except (tarfile.TarError, EOFError, ValueError) as error:
    stop("it's damaged, or not a .tar file (%s)" % error)
except OSError as error:
    sys.exit("Couldn't unpack %s: %s" % (name, error))

top = os.path.join(unpacked, "app-store")
repo = os.path.join(top, "repo")
try:
    with open(os.path.join(top, "version.json"), encoding="utf-8") as f:
        if json.load(f)["kind"] != "faya-spot-apps":
            stop("it's something else")
    if not os.path.isfile(os.path.join(top, "page/index.html")):
        stop("it has no page")
    # The signed file names the list, and the list names each app.
    with zipfile.ZipFile(os.path.join(repo, "entry.jar")) as jar:
        entry = json.loads(jar.read("entry.json"))
    index = os.path.join(repo, "index-v2.json")
    if sha256(index) != entry["index"]["sha256"]:
        stop("its list of apps isn't the signed one")
    with open(index, encoding="utf-8") as f:
        packages = json.load(f)["packages"]
    for package in packages.values():
        for version in package["versions"].values():
            file = version["file"]["name"].lstrip("/")
            if sha256(os.path.join(repo, file)) != version["file"]["sha256"]:
                stop("%s isn't the file in its list" % file)
except (OSError, KeyError, TypeError, ValueError, zipfile.BadZipFile) as error:
    stop("part of it is missing or can't be read (%s)" % error)

for item in ("page", "repo"):
    shutil.move(os.path.join(top, item), folder)
shutil.rmtree(unpacked)
os.mkdir(os.path.join(folder, ".faya-spot"))
with open(os.path.join(folder, ".faya-spot/installed"), "w", encoding="utf-8") as f:
    f.write(label + "\n")
# nginx reads the files as another user.
for path, folders, files in os.walk(folder):
    os.chmod(path, 0o755)
    for file in files:
        os.chmod(os.path.join(path, file), 0o644)
