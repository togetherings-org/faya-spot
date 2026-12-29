#!/usr/bin/env bash
# Checks steps/83-app-store.sh in test mode (FAYA_ROOT set, IIAB pretended, nginx installed), with a small stand-in for
# the real store. Run by .github/workflows/check.yml. It leaves the box as it found it.
set -euo pipefail

root="${FAYA_ROOT:?FAYA_ROOT is the pretend box}"
www="$root/library/www/html"
apps="$root/library/www/faya-spot-apps"
tile="$www/js-menu/menu-files/menu-defs/en-faya_spot_apps.json"
settings="$root/etc/faya-spot/settings.conf"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fail() { echo "$1" >&2; exit 1; }

# pack FILE TEXT: a stand-in with one "app", which holds TEXT.
pack() {
    python3 - "$1" "$2" <<'EOF'
import hashlib, io, json, os, sys, tarfile
path, text = sys.argv[1:]
app = text.encode()
listed = {"kind": "faya-spot-apps", "version": "2026-01-01", "apps": [{
    "id": "org.example", "title": "Example & more", "what": "An app.", "signer": "0" * 64, "license": "MIT",
    "source": None, "picture": None, "files": [{"name": "org.example_1.apk", "label": None, "code": 1, "version": "1.0",
    "size": len(app), "sha256": hashlib.sha256(app).hexdigest(), "min_sdk": 24, "processors": []}]}]}
files = {"apps.json": json.dumps(listed).encode(), "org.example_1.apk": app + (b" tampered" if "bad" in text else b"")}
if "extra" in text:
    files["other.apk"] = b"not in the list"
os.makedirs(os.path.dirname(path), exist_ok=True)
with tarfile.open(path, "w") as tar:
    for name, data in files.items():
        info = tarfile.TarInfo("app-store/" + name)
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
[[ "$(cat "$apps/site/org.example_1.apk")" == first ]]
grep -q "Example &amp; more" "$apps/site/index.html"
grep -q '"title": "Phone apps"' "$tile"
grep -q "en-faya_spot_apps" "$www/home/menu.json"
./install.sh > "$work/again.txt"
grep -q "Nothing to change" "$work/again.txt"

# An app that isn't the one in the list, one that isn't in it at all, and a damaged file: each stops the recipe, and what was there stays.
pack "$root/home/pi/store.tar" "bad"
if ./install.sh; then fail "an app that was changed should stop the recipe"; fi
pack "$root/home/pi/store.tar" "extra"
if ./install.sh; then fail "an app that isn't in the list should stop the recipe"; fi
head -c 3000 /dev/urandom > "$root/home/pi/store.tar"
if ./install.sh; then fail "a damaged file should stop the recipe"; fi
[[ "$(cat "$apps/site/org.example_1.apk")" == first ]]
[[ ! -e $root/library/www/faya-spot-apps-new ]]

# The release, put in the cache first: a wrong checksum stops the recipe, and the right one replaces the test store.
version="$(jq -r .version app-store/apps.json)"
cache="$root/var/cache/faya-spot/apps-$version"
rm "$settings"
pack "$cache/faya-spot-apps-$version.tar" "release"
echo "$(printf '0%.0s' {1..64})  faya-spot-apps-$version.tar" > "$cache/SHA256SUMS"
if ./install.sh; then fail "a wrong checksum should stop the recipe"; fi
pack "$cache/faya-spot-apps-$version.tar" "release"
(cd "$cache" && sha256sum -- *.tar > SHA256SUMS)
./install.sh
[[ "$(cat "$apps/installed")" == "release $version" && ! -e $cache ]]

# The page is made again when only the page changed.
echo "old" > "$apps/site/index.html"
./install.sh > "$work/page.txt"
grep -q "wrote /library/www/faya-spot-apps/site/index.html" "$work/page.txt"

# Behind a real nginx: IIAB's file types, the page, the list, and the apps.
mkdir "$work/www"
cp -R "$apps" "$work/www/"
chmod -R a+rX "$work"
sed "s|/library/www|$work/www|" "$root/etc/nginx/conf.d/faya-spot-apps.conf" > "$work/apps.conf"
cat > "$work/nginx.conf" <<EOF
events {}
pid $work/nginx.pid;
error_log stderr;
http {
  access_log off;
  include /etc/nginx/mime.types;
  default_type text/html;
  server { listen 127.0.0.1:8086; include $work/apps.conf; }
}
EOF
sudo nginx -t -c "$work/nginx.conf"
sudo nginx -c "$work/nginx.conf"
trap 'sudo nginx -s stop -c "$work/nginx.conf"; sleep 1; sudo rm -rf "$work"' EXIT
get() { curl -s -o /dev/null -w '%{http_code} %{content_type} %{redirect_url}' "http://127.0.0.1:8086$1"; }
# expect ADDRESS PATTERN
# shellcheck disable=SC2053 # the pattern has stars on purpose
expect() { [[ "$(get "$1")" == $2 ]] || fail "$1 gave: $(get "$1")"; }
curl -s -o "$work/page.html" http://127.0.0.1:8086/apps/
grep -q "Phone apps" "$work/page.html"
expect /apps "302 * http://127.0.0.1:8086/apps/"
expect /apps/apps.json "200 application/json*"
expect /apps/org.example_1.apk "200 application/vnd.android.package-archive*"
expect /apps/none.apk "404 *"
expect /apps/installed "404 *"
expect /apps/../installed "404 *"
curl -sI -o "$work/headers" http://127.0.0.1:8086/apps/
grep -qi "cache-control: no-cache" "$work/headers"

# A folder of that name that isn't ours is left alone.
mv "$apps/installed" "$work/ours"
if ./install.sh; then fail "someone else's folder should stop the recipe"; fi
mv "$work/ours" "$apps/installed"

# Turned off: all of it goes, the tile too.
echo "FAYA_APP_STORE=no" > "$settings"
./install.sh
[[ ! -e $apps && ! -e $root/etc/nginx/conf.d/faya-spot-apps.conf && ! -e $tile ]] || fail "turning it off left something"
if grep -q "faya_spot_apps" "$www/home/menu.json"; then fail "the tile is still in the menu"; fi
rm "$settings"
./install.sh > /dev/null
echo "app store: all good"
