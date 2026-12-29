#!/usr/bin/env python3
"""Make the app store a Faya Spot carries: an F-Droid repository, and a page to download the same apps from
(docs/app-store.md). Run by .github/workflows/app-store.yml.

    app-store.py fetch DIR                 download the apps in apps.json from F-Droid, checked, into DIR
    app-store.py build DIR FINGERPRINT     make the unsigned repository and the page in DIR
    app-store.py sign DIR KEY FINGERPRINT  sign it with KEY, a PEM file with the key and its certificate
    app-store.py check DIR FINGERPRINT     check a signed one: every app, and the signature
    app-store.py pack DIR VERSION OUT      put it in OUT/faya-spot-apps-VERSION.tar, with SHA256SUMS
    app-store.py contents DIR              list what's in it, for the release's notes

fetch and build need fdroidserver. The others need only Python, Java's jarsigner, and apksigner, so the job
with the real key runs as little code from elsewhere as possible.
"""
import hashlib
import html
import json
import os
import re
import secrets
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.request
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ADDRESS = "http://faya.spot/fdroid/repo"  # never https: a box only has HTTP (docs/help-page.md)
LIST = json.loads((HERE / "apps.json").read_text(encoding="utf-8"))
ANDROID = {21: "5", 22: "5.1", 23: "6", 24: "7", 25: "7.1", 26: "8", 27: "8.1", 28: "9", 29: "10", 30: "11", 31: "12",
           32: "12", 33: "13", 34: "14", 35: "15", 36: "16"}


def run(*command, **more):
    done = subprocess.run([str(c) for c in command], capture_output=True, text=True, **more)
    if done.returncode:
        sys.exit("%s failed:\n%s%s" % (command[0], done.stdout, done.stderr))
    return done.stdout


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def english(words):
    """The English text of something F-Droid keeps in several languages."""
    if not isinstance(words, dict):
        return words or ""
    return words.get("en-US") or words.get("en") or next(iter(words.values()), "")


def read_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def signer_of(apk):
    """The SHA-256 of the one certificate an app is signed with, from apksigner, which checks the signature too."""
    found = set(re.findall(r"certificate SHA-256 digest: ([0-9a-f]{64})", run("apksigner", "verify", "--print-certs", apk)))
    if len(found) != 1:
        sys.exit("%s should have one signer, not %d" % (Path(apk).name, len(found)))
    return found.pop()


def fetch(folder):
    from fdroidserver import common, index as fdroid_index
    common.get_config()  # finds jarsigner, which checks the list's signature
    source = LIST["source"]
    print("reading F-Droid's list")
    listed, _ = fdroid_index.download_repo_index_v2("%s?fingerprint=%s" % (source["address"], source["fingerprint"]))
    repo = folder / "repo"
    repo.mkdir(parents=True, exist_ok=True)
    about, problems = {}, []
    for app in LIST["apps"]:
        package = listed["packages"].get(app["id"])
        if not package:
            sys.exit("%s isn't in F-Droid's list" % app["id"])
        about[app["id"]] = {k: package["metadata"].get(k) for k in
                            ("name", "summary", "license", "sourceCode", "webSite", "categories")}
        icon = package["metadata"].get("icon")
        if icon:
            icon = english(icon)
            path = folder / "icons" / (app["id"] + ".png")
            path.parent.mkdir(exist_ok=True)
            with urllib.request.urlopen(source["address"] + icon["name"], timeout=60) as answer:
                path.write_bytes(answer.read())
            if sha256(path) != icon["sha256"]:
                sys.exit("%s's picture doesn't match F-Droid's list" % app["title"])
        by_code = {v["manifest"]["versionCode"]: v for v in package["versions"].values()}
        for wanted in app["versions"]:
            version = by_code.get(wanted["code"])
            if not version:
                sys.exit("%s has no version %d in F-Droid's list, only %s" % (app["id"], wanted["code"], sorted(by_code)))
            path = repo / ("%s_%d.apk" % (app["id"], wanted["code"]))
            print("downloading %s %s (%d)" % (app["title"], version["manifest"]["versionName"], wanted["code"]))
            with urllib.request.urlopen(source["address"] + version["file"]["name"], timeout=60) as answer, open(path, "wb") as f:
                shutil.copyfileobj(answer, f)
            if sha256(path) != version["file"]["sha256"]:
                sys.exit("%s doesn't match F-Droid's list" % path.name)
            signer = signer_of(path)
            if signer != app["signer"]:
                problems.append("%s is signed by %s, but apps.json has %s" % (path.name, signer, app["signer"]))
    if problems:
        sys.exit("\n".join(problems))
    (folder / "about.json").write_text(json.dumps(about, indent=2), encoding="utf-8")


def build(folder, fingerprint):
    """The unsigned repository with fdroidserver, then the page."""
    import yaml
    repo, about = folder / "repo", read_json(folder / "about.json")
    (folder / "config.yml").write_text(yaml.safe_dump({
        "repo_url": ADDRESS, "repo_name": "Faya Spot", "archive_older": 0, "repo_icon": "icon.png",
        # It insists on a key here even when it isn't signing, but only puts it in the older lists, which go below.
        "repo_pubkey": fingerprint,
        "repo_description": "Apps from your Faya Spot, with no internet. Copied unchanged from F-Droid."}), encoding="utf-8")
    (folder / "config.yml").chmod(0o600)
    (repo / "icons").mkdir(exist_ok=True)
    shutil.copyfile(HERE / "icon.png", folder / "icon.png")
    shutil.copyfile(HERE / "icon.png", repo / "icons" / "icon.png")
    (folder / "metadata").mkdir(exist_ok=True)
    for app in LIST["apps"]:
        info = about[app["id"]]
        (folder / "metadata" / (app["id"] + ".yml")).write_text(yaml.safe_dump({
            "Name": app["title"], "Summary": english(info["summary"])[:80], "Description": app["what"],
            "License": info["license"] or "Unknown", "SourceCode": info["sourceCode"] or "", "WebSite": info["webSite"] or "",
            "Categories": info["categories"] or ["System"], "AllowedAPKSigningKeys": app["signer"],
            "CurrentVersionCode": max(v["code"] for v in app["versions"])}, sort_keys=False), encoding="utf-8")
        picture = folder / "icons" / (app["id"] + ".png")
        if picture.exists():
            images = folder / "metadata" / app["id"] / "en-US" / "images"
            images.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(picture, images / "icon.png")
    run("fdroid", "update", "--nosign", cwd=folder)
    # Only what F-Droid 1.15 and newer read: the older lists would need an old kind of signature, and fdroidserver's own
    # page has a link that phones can't open here.
    keep = {"entry.json", "index-v2.json"}
    for path in repo.iterdir():
        if path.is_file() and path.suffix != ".apk" and path.name not in keep:
            path.unlink()
    shutil.rmtree(repo / "status", ignore_errors=True)
    for path in repo.glob("icons-*"):
        if not any(path.iterdir()):
            path.rmdir()
    check_apps(folder)
    make_page(folder, fingerprint)


def versions(folder):
    """{app id: {version code: its entry in the list}}"""
    listed = read_json(folder / "repo" / "index-v2.json")
    return {i: {v["manifest"]["versionCode"]: v for v in p["versions"].values()} for i, p in listed["packages"].items()}


def check_apps(folder):
    """Exactly the apps and versions in apps.json, each the file the list says, signed by who apps.json says."""
    repo = folder / "repo"
    entry = read_json(repo / "entry.json")
    if entry["index"]["name"] != "/index-v2.json" or sha256(repo / "index-v2.json") != entry["index"]["sha256"]:
        sys.exit("index-v2.json isn't the list entry.json names")
    listed = versions(folder)
    wanted = {a["id"]: sorted(v["code"] for v in a["versions"]) for a in LIST["apps"]}
    if {i: sorted(v) for i, v in listed.items()} != wanted:
        sys.exit("the list has %s, but apps.json has %s" % ({i: sorted(v) for i, v in listed.items()}, wanted))
    files = set()
    for app in LIST["apps"]:
        for version in listed[app["id"]].values():
            path = repo / version["file"]["name"].lstrip("/")
            files.add(path.name)
            if path.parent != repo or sha256(path) != version["file"]["sha256"]:
                sys.exit("%s isn't the file in the list" % path.name)
            if signer_of(path) != app["signer"]:
                sys.exit("%s isn't signed by who apps.json says" % path.name)
    if files != {p.name for p in repo.glob("*.apk")}:
        sys.exit("there are apps in the folder that aren't in the list")


def make_page(folder, fingerprint):
    import qrcode
    import qrcode.image.svg
    page, repo = folder / "page", folder / "repo"
    shutil.rmtree(page, ignore_errors=True)
    page.mkdir()
    listed, cards = read_json(repo / "index-v2.json")["packages"], []
    codes = versions(folder)
    for app in LIST["apps"]:
        first = codes[app["id"]][app["versions"][0]["code"]]
        # The app's picture from F-Droid's list, or else one fdroidserver took out of the app.
        icons = [p for p in [folder / "icons" / (app["id"] + ".png")] if p.exists()] or [
            p for size in ("240", "320", "160") for p in sorted((repo / ("icons-" + size)).glob(app["id"] + ".*.png"))]
        picture = ""
        if icons:
            shutil.copyfile(icons[0], page / (app["id"] + ".png"))
            picture = '<img src="%s.png" alt="" width="56" height="56">' % app["id"]
        buttons = []
        for number, wanted in enumerate(app["versions"]):
            version = codes[app["id"]][wanted["code"]]
            buttons.append('<a class="%s" href="/fdroid/repo%s">%s <span>(%d MB)</span></a>' % (
                "other" if number else "go", html.escape(version["file"]["name"]),
                html.escape(wanted.get("label", "Download")), round(version["file"]["size"] / 1e6)))
        needs = ANDROID.get(first["manifest"]["usesSdk"]["minSdkVersion"])
        if not needs:
            sys.exit("%s: add its oldest Android to ANDROID" % app["id"])
        source = listed[app["id"]]["metadata"].get("sourceCode")
        cards.append('<li id="%s">%s<div><h3>%s</h3><p>%s</p><p class="small">For Android %s and newer. Version %s.%s</p>%s</div></li>' % (
            app["id"], picture, html.escape(app["title"]), html.escape(app["what"]), needs,
            html.escape(first["manifest"]["versionName"]),
            ' <a href="%s">Source code</a> (needs the internet).' % html.escape(source) if source else "", "".join(buttons)))
    address = "%s?fingerprint=%s" % (ADDRESS, fingerprint.upper())
    qrcode.make(address, image_factory=qrcode.image.svg.SvgPathImage).save(str(page / "qr.svg"))
    text = (HERE / "page.html").read_text(encoding="utf-8")
    for key, value in (("APPS", "\n".join(cards)), ("ADDRESS", html.escape(address)),
                       # An app link that names F-Droid, since F-Droid 2 has no link of its own for plain HTTP.
                       ("OPEN", html.escape("intent://fdroid.link/#%s#Intent;scheme=https;package=org.fdroid.fdroid;end" % address))):
        if "{{%s}}" % key not in text:
            sys.exit("page.html has no {{%s}}" % key)
        text = text.replace("{{%s}}" % key, value)
    (page / "index.html").write_text(text, encoding="utf-8")


def certificate_fingerprint(pem):
    with tempfile.NamedTemporaryFile("w", suffix=".pem") as f:
        f.write(pem)
        f.flush()
        said = run("openssl", "x509", "-in", f.name, "-noout", "-fingerprint", "-sha256")
    return said.strip().split("=")[1].replace(":", "").lower()


def sign(folder, key, fingerprint):
    pem = Path(key).read_text(encoding="ascii")
    if "PRIVATE KEY-----" not in pem or "BEGIN CERTIFICATE-----" not in pem:
        sys.exit("The key should be the whole file app-store/make-key.sh made, with the key and its certificate.")
    if certificate_fingerprint(pem) != fingerprint.lower():
        sys.exit("This isn't the key in app-store/fingerprint.txt. Signing with another one would stop phones that know the first.")
    check_apps(folder)
    repo = folder / "repo"
    jar = repo / "entry.jar"
    with zipfile.ZipFile(jar, "w", zipfile.ZIP_DEFLATED) as z:
        z.write(repo / "entry.json", "entry.json")
    with tempfile.TemporaryDirectory() as private:
        # apksigner wants a Java kind of file, so make one that's gone when this ends.
        env = dict(os.environ, STORE_PASS=secrets.token_hex(16))
        store = Path(private) / "key.p12"
        run("openssl", "pkcs12", "-export", "-in", key, "-out", store, "-name", "app-store", "-passout", "env:STORE_PASS", env=env)
        # The same settings as fdroidserver's own signing.
        run("apksigner", "sign", "--min-sdk-version", "23", "--max-sdk-version", "24", "--v1-signing-enabled", "true",
            "--v2-signing-enabled", "false", "--v3-signing-enabled", "false", "--v4-signing-enabled", "false",
            "--ks", store, "--ks-type", "PKCS12", "--ks-key-alias", "app-store", "--ks-pass", "env:STORE_PASS", jar, env=env)
    check(folder, fingerprint)


def check(folder, fingerprint):
    """What F-Droid checks on a phone: entry.jar is signed, by the certificate with this fingerprint."""
    check_apps(folder)
    repo = folder / "repo"
    said = run("jarsigner", "-verify", repo / "entry.jar")
    if "jar verified" not in said:
        sys.exit("entry.jar isn't signed properly:\n" + said)
    with zipfile.ZipFile(repo / "entry.jar") as z:
        if z.read("entry.json") != (repo / "entry.json").read_bytes():
            sys.exit("entry.jar holds another entry.json")
        blocks = [n for n in z.namelist() if re.fullmatch(r"META-INF/[^/]+\.(RSA|EC|DSA)", n)]
        if len(blocks) != 1:
            sys.exit("entry.jar should have one signature")
        block = z.read(blocks[0])
    pem = subprocess.run(["openssl", "pkcs7", "-inform", "DER", "-print_certs"], input=block, capture_output=True, check=True).stdout.decode()
    if pem.count("BEGIN CERTIFICATE") != 1 or certificate_fingerprint(pem[pem.index("-----BEGIN"):]) != fingerprint.lower():
        sys.exit("entry.jar is signed by another key")
    print("checked: signed by %s" % fingerprint.lower())


def pack(folder, version, out):
    out.mkdir(parents=True, exist_ok=True)
    name = "faya-spot-apps-%s.tar" % version
    (folder / "version.json").write_text(json.dumps({"kind": "faya-spot-apps", "version": version}) + "\n", encoding="utf-8")

    def tidy(info):
        info.uid = info.gid = 0
        info.uname = info.gname = ""
        info.mode = 0o755 if info.isdir() else 0o644
        return info
    # Not compressed: apps already are.
    with tarfile.open(out / name, "w") as tar:
        for part in ("version.json", "page", "repo"):
            tar.add(folder / part, "app-store/" + part, filter=tidy)
    (out / "SHA256SUMS").write_text("%s  %s\n" % (sha256(out / name), name), encoding="utf-8", newline="\n")
    print("%s: %d MB" % (name, (out / name).stat().st_size / 1e6))


def contents(folder):
    listed, codes = read_json(folder / "repo" / "index-v2.json")["packages"], versions(folder)
    for app in LIST["apps"]:
        about = listed[app["id"]]["metadata"]
        found = [codes[app["id"]][v["code"]] for v in app["versions"]]
        print("- **%s** %s (%s), %s%s" % (
            app["title"], found[0]["manifest"]["versionName"],
            ", ".join("%d MB" % round(v["file"]["size"] / 1e6) for v in found), about.get("license", "licence unknown"),
            ": " + about["sourceCode"] if about.get("sourceCode") else ""))


def main():
    actions = {"contents": (contents, 1), "fetch": (fetch, 1), "build": (build, 2), "sign": (sign, 3), "check": (check, 2), "pack": (pack, 3)}
    action, args = (sys.argv[1] if len(sys.argv) > 1 else ""), sys.argv[2:]
    if action not in actions or len(args) != actions[action][1]:
        sys.exit(__doc__)
    args[0] = Path(args[0]).resolve()
    if action == "pack":
        args[2] = Path(args[2])
    elif len(args) > 1 and not re.fullmatch("[0-9a-fA-F]{64}", args[-1]):
        sys.exit("The fingerprint should be 64 letters and digits, not %r" % args[-1])
    actions[action][0](*args)


if __name__ == "__main__":
    main()
