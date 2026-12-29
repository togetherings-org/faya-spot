#!/usr/bin/env python3
"""Collect the phone apps a Faya Spot offers (docs/app-store.md). Run by .github/workflows/app-store.yml.

    app-store.py fetch DIR      download the apps in apps.json from F-Droid, checked, into DIR/app-store
    app-store.py pack DIR OUT   put them in OUT/faya-spot-apps-VERSION.tar, with SHA256SUMS
    app-store.py contents DIR   list what's in it, for the release's notes

fetch needs fdroidserver (to check the signature on F-Droid's list) and apksigner.
DIR/app-store gets the apps, their pictures, and apps.json, which says what each file is (files/app-store.py reads it).
"""
import hashlib
import json
import re
import shutil
import subprocess
import sys
import tarfile
import urllib.request
from pathlib import Path

LIST = json.loads((Path(__file__).resolve().parent / "apps.json").read_text(encoding="utf-8"))


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def signer_of(apk):
    """The SHA-256 of the one certificate an app is signed with, from apksigner, which checks the signature too."""
    done = subprocess.run(["apksigner", "verify", "--print-certs", str(apk)], capture_output=True, text=True)
    if done.returncode:
        sys.exit("%s isn't signed properly:\n%s%s" % (apk.name, done.stdout, done.stderr))
    found = set(re.findall(r"certificate SHA-256 digest: ([0-9a-f]{64})", done.stdout))
    if len(found) != 1:
        sys.exit("%s should have one signer, not %d" % (apk.name, len(found)))
    return found.pop()


def download(file, path):
    """A file from F-Droid's list, checked against it."""
    with urllib.request.urlopen(LIST["source"]["address"] + file["name"], timeout=60) as answer, open(path, "wb") as f:
        shutil.copyfileobj(answer, f)
    if sha256(path) != file["sha256"]:
        sys.exit("%s doesn't match F-Droid's list" % path.name)


def fetch(folder):
    from fdroidserver import common, index
    common.get_config()  # finds jarsigner, which checks the list's signature
    print("reading F-Droid's list")
    listed, _ = index.download_repo_index_v2("%s?fingerprint=%s" % (LIST["source"]["address"], LIST["source"]["fingerprint"]))
    shutil.rmtree(folder / "app-store", ignore_errors=True)
    store = folder / "app-store"
    store.mkdir(parents=True)
    apps, problems = [], []
    for app in LIST["apps"]:
        package = listed["packages"].get(app["id"])
        if not package:
            sys.exit("%s isn't in F-Droid's list" % app["id"])
        about = package["metadata"]
        entry = {"id": app["id"], "title": app["title"], "what": app["what"], "signer": app["signer"],
                 "license": about.get("license"), "source": about.get("sourceCode"), "picture": None, "files": []}
        icons = about.get("icon") or {}
        icon = icons.get("en-US") or next(iter(icons.values()), None)
        if icon and icon["name"].endswith(".png"):
            entry["picture"] = app["id"] + ".png"
            download(icon, store / entry["picture"])
        by_code = {v["manifest"]["versionCode"]: v for v in package["versions"].values()}
        for wanted in app["versions"]:
            version = by_code.get(wanted["code"])
            if not version:
                sys.exit("%s has no version %d in F-Droid's list, only %s" % (app["id"], wanted["code"], sorted(by_code)))
            manifest = version["manifest"]
            name = "%s_%d.apk" % (app["id"], wanted["code"])
            print("downloading %s %s (%d)" % (app["title"], manifest["versionName"], wanted["code"]))
            download(version["file"], store / name)
            signer = signer_of(store / name)
            if signer != app["signer"]:
                problems.append("%s is signed by %s, but apps.json has %s" % (name, signer, app["signer"]))
            entry["files"].append({
                "name": name, "label": wanted.get("label"), "code": wanted["code"], "version": manifest["versionName"],
                "size": version["file"]["size"], "sha256": version["file"]["sha256"],
                "min_sdk": manifest["usesSdk"]["minSdkVersion"],
                "processors": manifest.get("nativecode") or []})  # empty: any phone
        apps.append(entry)
    if problems:
        sys.exit("\n".join(problems))
    (store / "apps.json").write_text(json.dumps(
        {"kind": "faya-spot-apps", "version": LIST["version"], "apps": apps}, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")


def pack(folder, out):
    out.mkdir(parents=True, exist_ok=True)
    name = "faya-spot-apps-%s.tar" % LIST["version"]

    def tidy(info):
        info.uid = info.gid = 0
        info.uname = info.gname = ""
        info.mode = 0o755 if info.isdir() else 0o644
        return info
    with tarfile.open(out / name, "w") as tar:  # not compressed: apps already are
        tar.add(folder / "app-store", "app-store", filter=tidy)
    (out / "SHA256SUMS").write_text("%s  %s\n" % (sha256(out / name), name), encoding="utf-8", newline="\n")
    print("%s: %d MB" % (name, (out / name).stat().st_size / 1e6))


def contents(folder):
    for app in json.loads((folder / "app-store/apps.json").read_text(encoding="utf-8"))["apps"]:
        print("- **%s** %s (%s), %s%s" % (
            app["title"], app["files"][0]["version"], ", ".join("%d MB" % round(f["size"] / 1e6) for f in app["files"]),
            app["license"] or "licence unknown", ": " + app["source"] if app["source"] else ""))


def main():
    actions = {"fetch": (fetch, 1), "pack": (pack, 2), "contents": (contents, 1)}
    action, args = (sys.argv[1] if len(sys.argv) > 1 else ""), sys.argv[2:]
    if action not in actions or len(args) != actions[action][1]:
        sys.exit(__doc__)
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}(\.\d+)?", LIST["version"]):
        sys.exit("apps.json's version should be a date like 2026-12-29, not %r" % LIST["version"])
    actions[action][0](*[Path(a).resolve() for a in args])


if __name__ == "__main__":
    main()
