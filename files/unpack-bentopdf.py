#!/usr/bin/env python3
"""Unpack a BentoPDF build (plans#66) into an empty folder. Run by steps/82-bentopdf.sh.

    unpack-bentopdf.py ARCHIVE FOLDER LABEL

The archive holds one folder, with bentopdf/ (the pages) and nginx.conf. The pages go straight into FOLDER, and
FOLDER/.faya-spot/ gets nginx.conf and "installed", which says LABEL. It stops with a message, and exits 1, when
the archive isn't whole or isn't a build for the box. Python reads .tar.xz files itself, so the box needs no
other program, and its "data" filter refuses anything that would land outside the folder.
"""
import json
import lzma
import os
import shutil
import sys
import tarfile

archive, folder, label = sys.argv[1:4]
name = os.path.basename(archive)
unpacked = os.path.join(folder, ".unpacked")


def stop(why):
    sys.exit("%s isn't a BentoPDF build for the box: %s." % (name, why))


try:
    # Unpacked through lzma rather than by tarfile itself, which takes a file that was cut off for a whole one.
    with lzma.open(archive) as data:
        with tarfile.open(fileobj=data, mode="r|") as tar:
            tar.extractall(unpacked, filter="data")
        while data.read(1 << 20):  # to the end, where .xz files have their own checksum
            pass
except OSError as error:
    sys.exit("Couldn't unpack %s: %s" % (name, error))
except (lzma.LZMAError, tarfile.TarError, EOFError, ValueError) as error:
    stop("it's damaged, or not a .tar.xz file (%s)" % error)

tops = os.listdir(unpacked)
if len(tops) != 1:
    stop("it should hold one folder")
top = os.path.join(unpacked, tops[0])
pages = os.path.join(top, "bentopdf")
for wanted in ("nginx.conf", "bentopdf/index.html", "bentopdf/source/build.json"):
    if not os.path.isfile(os.path.join(top, wanted)):
        stop("it has no " + wanted)
try:
    with open(os.path.join(pages, "source/build.json"), encoding="utf-8") as f:
        build = json.load(f)["build"]
except (KeyError, TypeError, ValueError):
    stop("its build.json can't be read")
if build != "box":
    stop('it\'s the "%s" build' % build)

ours = os.path.join(folder, ".faya-spot")
os.mkdir(ours)
shutil.move(os.path.join(top, "nginx.conf"), ours)
for item in os.listdir(pages):
    shutil.move(os.path.join(pages, item), folder)
shutil.rmtree(unpacked)
with open(os.path.join(ours, "installed"), "w", encoding="utf-8") as f:
    f.write(label + "\n")
# nginx reads the files as another user.
for path, folders, files in os.walk(folder):
    os.chmod(path, 0o755)
    for file in files:
        os.chmod(os.path.join(path, file), 0o644)
