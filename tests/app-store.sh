#!/usr/bin/env bash
# Checks steps/83-app-store.sh in test mode (FAYA_ROOT set, IIAB pretended, nginx installed), with a small stand-in for
# the real store. Run by .github/workflows/check.yml. It leaves the box as it found it.
set -euo pipefail

root="${FAYA_ROOT:?FAYA_ROOT is the pretend box}"
www="$root/library/www/html"
apps="$root/library/www/offline-app-store"
tile="$www/js-menu/menu-files/menu-defs/en-faya_spot_apps.json"
settings="$root/etc/faya-spot/settings.conf"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fail() { echo "$1" >&2; exit 1; }

# pack FILE TEXT: a stand-in with one "app", which holds TEXT.
pack() {
    python3 - "$1" "$2" <<'EOF'
import gzip, hashlib, io, json, os, sys, tarfile, zipfile
path, text = sys.argv[1:]
app = text.encode()
listed = {"kind": "offline-app-store", "version": "0.1.0", "apps": [{
    "id": "org.example", "files": [{"name": "org.example_1.apk", "path": "fdroid/repo/org.example_1.apk", "sha256": hashlib.sha256(app).hexdigest()}]}]}
sha = lambda data: hashlib.sha256(data).hexdigest()
index, diff = b'{"packages": {}}' + b" " * 2000, b'{"diff": 1}'
jar = io.BytesIO()
with zipfile.ZipFile(jar, "w") as z:
    z.writestr("entry.json", json.dumps({"index": {"name": "/index-v2.json", "sha256": sha(index)},
                                         "diffs": {"5": {"name": "/diff/5.json", "sha256": sha(diff)}}}))
files = {"app-store/apps.json": json.dumps(listed).encode(), "app-store/index.html": b"Phone apps",
         "nginx.conf": b"location ^~ /app-store/ { root /library/www/offline-app-store; }", "fdroid/repo/org.example_1.apk": app + (b" tampered" if "bad" in text else b""),
         "fdroid/repo/entry.jar": jar.getvalue(), "fdroid/repo/index-v2.json.gz": gzip.compress(index + (b" " if "wrong list" in text else b"")),
         "fdroid/repo/diff/5.json.gz": gzip.compress(diff)}
if "no diff" in text:
    del files["fdroid/repo/diff/5.json.gz"]
os.makedirs(os.path.dirname(path), exist_ok=True)
with tarfile.open(path, "w") as tar:
    for name, data in files.items():
        info = tarfile.TarInfo("offline-app-store-0.1.0/" + name)
        info.size = len(data)
        tar.addfile(info, io.BytesIO(data))
EOF
}

# With nothing to install, there's nothing on the box, and no tile.
./install.sh > "$work/none.txt"
grep -q "test mode: not downloading SHA256SUMS" "$work/none.txt"
[[ ! -e $apps && ! -e $tile ]] || fail "there's a store that was never installed"

# A store from a file on the box.
mkdir -p "$root/etc/faya-spot"
pack "$root/home/pi/store.tar" "first"
echo "FAYA_APP_STORE_FROM=/home/pi/store.tar" > "$settings"
./install.sh
[[ "$(cat "$apps/fdroid/repo/org.example_1.apk")" == first ]]
grep -q '"title": "Phone apps"' "$tile"
grep -q '"start_url": "app-store/"' "$tile"
grep -q "en-faya_spot_apps" "$www/home/menu.json"
./install.sh > "$work/again.txt"
grep -q "Nothing to change" "$work/again.txt"

# An app that isn't the one in the list, a list that isn't the signed one, a missing part of it, and a
# damaged file: each stops the recipe, and what was there stays.
pack "$root/home/pi/store.tar" "bad"
if ./install.sh; then fail "an app that was changed should stop the recipe"; fi
for wrong in "wrong list" "no diff"; do
    pack "$root/home/pi/store.tar" "$wrong"
    if ./install.sh > "$work/wrong.txt" 2>&1; then fail "'$wrong' should stop the recipe"; fi
    grep -q "isn't a build of the offline app store" "$work/wrong.txt"
done
head -c 3000 /dev/urandom > "$root/home/pi/store.tar"
if ./install.sh; then fail "a damaged file should stop the recipe"; fi
[[ "$(cat "$apps/fdroid/repo/org.example_1.apk")" == first ]]
[[ ! -e $root/library/www/faya-spot-app-store-new ]]

# The release, put in the cache first: a wrong checksum stops the recipe, and the right one replaces the test store.
version="$(sed -n 's/^apps_version=.*:-\([0-9.]*\)}"$/\1/p' steps/83-app-store.sh)"
cache="$root/var/cache/faya-spot/offline-app-store-$version"
rm "$settings"
pack "$cache/offline-app-store-$version.tar" "release"
echo "$(printf '0%.0s' {1..64})  offline-app-store-$version.tar" > "$cache/SHA256SUMS"
if ./install.sh; then fail "a wrong checksum should stop the recipe"; fi
pack "$cache/offline-app-store-$version.tar" "release"
(cd "$cache" && sha256sum -- *.tar > SHA256SUMS)
./install.sh
[[ "$(cat "$apps/.faya-spot/installed")" == "release $version" && ! -e $cache ]]

# The nginx settings are the store's own. How nginx serves it is tested where it's made (offline-app-store).
grep -q "root /library/www/offline-app-store;" "$root/etc/nginx/conf.d/faya-spot-app-store.conf"

# A folder of that name that isn't ours is left alone.
mv "$apps/.faya-spot/installed" "$work/ours"
if ./install.sh; then fail "someone else's folder should stop the recipe"; fi
mv "$work/ours" "$apps/.faya-spot/installed"

# Turned off: all of it goes, the tile too.
echo "FAYA_APP_STORE=no" > "$settings"
./install.sh
[[ ! -e $apps && ! -e $root/etc/nginx/conf.d/faya-spot-app-store.conf && ! -e $tile ]] || fail "turning it off left something"
if grep -q "faya_spot_apps" "$www/home/menu.json"; then fail "the tile is still in the menu"; fi
rm "$settings"
./install.sh > /dev/null
echo "app store: all good"
