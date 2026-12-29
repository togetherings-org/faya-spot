# The app store for phones (plans#27, docs/app-store.md). Sourced by install.sh. Switch: FAYA_APP_STORE.
#
# A page of Android apps at /apps/, so phones can install them from the box with no internet. The apps are unchanged
# copies from F-Droid. Beside the page, the box is a mirror of the real F-Droid store at /fdroid/repo, with F-Droid's own
# signed list and the files for only these apps, so the F-Droid app can also update them from the box. This step installs a release made by the App store workflow, checked against the release's
# SHA256SUMS, in /library/www/faya-spot-apps, and makes the page for it. The home page step adds the tile.
#
# - The version is the one in app-store/apps.json. The download (about 110 MB) goes to
#   /var/cache/faya-spot/apps-<version> and is removed once installed. A box without internet can be given the release's
#   two files in that folder first. When it can't be downloaded, the step says so and leaves things as they are, so the
#   rest of the recipe still runs.
# - FAYA_APP_STORE_FROM installs the apps from a file on the box instead, to try them before their release.
# - The new files are unpacked beside the old ones, checked, and take their place in one move. The file "installed" in
#   the folder says what's there.
# Turning the step off removes all of it. Apps people installed stay on their phones.
#
# Settings: FAYA_APP_STORE_VERSION (a release's version), and FAYA_APP_STORE_FROM.
# shellcheck shell=bash disable=SC2154 # $here is install.sh's folder

echo "App store for phones:"
apps_version="${FAYA_APP_STORE_VERSION:-$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["version"])' "$here/app-store/apps.json")}"
apps_from="${FAYA_APP_STORE_FROM:-}"
apps_dir=/library/www/faya-spot-apps
apps_new=$apps_dir-new
apps_old=$apps_dir-old
apps_nginx=/etc/nginx/conf.d/faya-spot-apps.conf
apps_cache="/var/cache/faya-spot/apps-$apps_version"
apps_release="https://github.com/togetherings-org/faya-spot/releases/download/apps-$apps_version"

# apps_installed: what's in the folder, as "release 2026-12-29" or "file <SHA-256>" (empty: nothing of ours).
apps_installed() { cat "$FAYA_ROOT$apps_dir/installed" 2>/dev/null || true; }

# apps_room MB: whether there's room for this many MB, and 1 GB left over.
apps_room() {
    mkdir -p "$FAYA_ROOT/library/www"
    if (( $(df --output=avail -B1000000 "$FAYA_ROOT/library/www" | tail -n 1) < $1 + 1000 )); then
        echo "  not enough room: it needs $1 MB, and 1 GB left over"
        return 1
    fi
}

# apps_get FILE: a file from the release into the cache, unless it's already there. False if it can't.
apps_get() {
    local path="$FAYA_ROOT$apps_cache/$1"
    [[ -f $path ]] && return
    if [[ -n $FAYA_ROOT ]]; then
        echo "  (test mode: not downloading $1)"
        return 1
    fi
    echo "  downloading $1"
    # -C -: carries on from where a download that was cut off had got to.
    if ! curl -fsSL --connect-timeout 20 --speed-limit 1000 --speed-time 60 --retry 3 -C - -o "$path.part" "$apps_release/$1"; then
        echo "  couldn't download it, skipped. Check the internet, then run this again: it carries on from here."
        return 1
    fi
    mv "$path.part" "$path"
}

# apps_install FILE LABEL: unpack the apps and put them in place. LABEL is what the file "installed" says.
apps_install() {
    rm -rf "$FAYA_ROOT${apps_new:?}" "$FAYA_ROOT${apps_old:?}"
    mkdir -p "$FAYA_ROOT$apps_new" "$(dirname "$FAYA_ROOT$apps_dir")"
    if ! python3 "$here/files/app-store.py" unpack "$1" "$FAYA_ROOT$apps_new" "$2"; then
        rm -rf "$FAYA_ROOT${apps_new:?}"
        return 1
    fi
    if [[ -d $FAYA_ROOT$apps_dir ]]; then mv "$FAYA_ROOT$apps_dir" "$FAYA_ROOT$apps_old" || return 1; fi
    mv "$FAYA_ROOT$apps_new" "$FAYA_ROOT$apps_dir" || return 1
    rm -rf "$FAYA_ROOT${apps_old:?}"
    echo "  installed the phone apps in $apps_dir ($2)"
    FAYA_CHANGED=$((FAYA_CHANGED + 1))
}

if step_enabled APP_STORE; then
    if [[ ! $apps_version =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}(\.[0-9]+)?$ ]]; then
        echo "FAYA_APP_STORE_VERSION must be a release's version like 2026-12-29, not '$apps_version'." >&2
        exit 1
    fi
    if [[ -n $apps_from && ! -f $FAYA_ROOT$apps_from ]]; then
        echo "FAYA_APP_STORE_FROM is '$apps_from', but there's no such file." >&2
        exit 1
    fi
    if [[ -e $FAYA_ROOT$apps_dir && -z "$(apps_installed)" ]]; then
        echo "$apps_dir is there, but faya-spot didn't make it. Move it away, or set FAYA_APP_STORE=no." >&2
        exit 1
    fi
    apps_changed_before=$FAYA_CHANGED

    if [[ -n $apps_from ]]; then
        # From a file on the box.
        apps_label="file $(sha256sum < "$FAYA_ROOT$apps_from" | cut -d' ' -f1)"
        if [[ "$(apps_installed)" != "$apps_label" ]] && apps_room 120; then
            apps_install "$FAYA_ROOT$apps_from" "$apps_label" || exit 1
        fi
    elif [[ "$(apps_installed)" != "release $apps_version" ]]; then
        # The release: its checksums, then the apps, checked against them.
        apps_name="faya-spot-apps-$apps_version.tar"
        mkdir -p "$FAYA_ROOT$apps_cache"
        if apps_room 240 && apps_get SHA256SUMS && apps_get "$apps_name"; then
            apps_expected="$(awk -v f="$apps_name" '$2 == f { print $1 }' "$FAYA_ROOT$apps_cache/SHA256SUMS")"
            if [[ -z $apps_expected || "$(sha256sum < "$FAYA_ROOT$apps_cache/$apps_name" | cut -d' ' -f1)" != "$apps_expected" ]]; then
                rm -rf "$FAYA_ROOT${apps_cache:?}"
                echo "$apps_name from the apps' release doesn't match its checksum, so it was removed." >&2
                exit 1
            fi
            apps_install "$FAYA_ROOT$apps_cache/$apps_name" "release $apps_version" || exit 1
            rm -rf "$FAYA_ROOT${apps_cache%/*}"/apps-*
        fi
        rmdir "$FAYA_ROOT$apps_cache" 2>/dev/null || true
    fi

    if [[ -n "$(apps_installed)" ]]; then
        # Made on the box, so the page can change without new apps, and apps without a new page.
        apps_page="$(python3 "$here/files/app-store.py" page "$FAYA_ROOT$apps_dir")" || exit 1
        put_file "$apps_dir/site/apps/index.html" 644 <<< "$apps_page" || true
        if put_file "$apps_nginx" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# The app store for phones (plans#27): the page at /apps/, and a mirror of F-Droid's store, with only our apps.
location = /apps {
    return 302 /apps/;
}
location ^~ /apps/ {
    root $apps_dir/site;
    index index.html;
    expires -1;
}
# Someone who opens the mirror's address in a browser gets the page.
location ~ ^/fdroid(/(repo/?)?)?\$ {
    return 302 /apps/;
}
location ^~ /fdroid/repo/ {
    root $apps_dir/site;
    location = /fdroid/repo/ {
        return 302 /apps/;
    }
    # F-Droid's list. Phones ask for the small one (.gz), and check for a new one each time. No carrying on halfway:
    # they count in the whole file's size, not the small one's.
    location ~ (\.json|/entry\.jar)\$ {
        root $apps_dir/site;
        gzip_static on;
        max_ranges 0;
        expires -1;
    }
    # nginx's own list of file types has no Android apps, though IIAB's does. Without the type, phones can't open them.
    location ~ \.apk\$ {
        root $apps_dir/site;
        types { }
        default_type application/vnd.android.package-archive;
    }
}
EOF
        then
            if [[ -z $FAYA_ROOT ]] && ! apps_check="$(nginx -t -q 2>&1)"; then
                echo "$apps_check" >&2
                rm -f "$apps_nginx"
                exit 1
            fi
            reload_service nginx
        fi
        if [[ $FAYA_CHANGED -eq $apps_changed_before ]]; then echo "  up to date ($(apps_installed | cut -c1-20))"; fi
    fi
else
    apps_removed=0
    if remove_file "$apps_nginx"; then apps_removed=1; reload_service nginx; fi
    if [[ -n "$(apps_installed)" ]]; then
        rm -rf "$FAYA_ROOT${apps_dir:?}"
        echo "  removed $apps_dir"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
        apps_removed=1
    fi
    rm -rf "$FAYA_ROOT${apps_new:?}" "$FAYA_ROOT${apps_old:?}" "$FAYA_ROOT${apps_cache%/*}"/apps-*
    if [[ $apps_removed -eq 0 ]]; then echo "  turned off"; fi
fi
