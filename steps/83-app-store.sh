# The app store for phones (plans#27, docs/app-store.md). Sourced by install.sh. Switch: FAYA_APP_STORE.
#
# A page of Android apps at /apps/, and the same apps as an F-Droid repository at /fdroid/repo, so phones can install
# apps and get updates from the box with no internet. This step installs a release of the store made by the App store
# workflow, checked against the release's SHA256SUMS, in /library/www/html/fdroid. The home page step adds the tile.
#
# - The download (about 110 MB) goes to /var/cache/faya-spot/apps-<version> and is removed once installed. A box
#   without internet can be given the release's two files in that folder first. When it can't be downloaded, the step
#   says so and leaves things as they are, so the rest of the recipe still runs.
# - FAYA_APP_STORE_FROM installs a store from a file on the box instead, to try one before its release. One made on a
#   branch is signed with a test key: phones that add it have to remove it again before they can add the real one.
# - The new files are unpacked beside the old ones, checked, and take their place in one move.
#   .faya-spot/installed in the folder says what's there.
# Turning the step off removes all of it. Apps people installed stay on their phones.
#
# Settings: FAYA_APP_STORE_VERSION (a release's date), and FAYA_APP_STORE_FROM.
# shellcheck shell=bash disable=SC2154 # $here is install.sh's folder

echo "App store for phones:"
apps_version="${FAYA_APP_STORE_VERSION:-2026-12-29}"
apps_from="${FAYA_APP_STORE_FROM:-}"
apps_dir=/library/www/html/fdroid
apps_new=/library/www/faya-spot-apps-new
apps_old=/library/www/faya-spot-apps-old
apps_nginx=/etc/nginx/conf.d/faya-spot-apps.conf
apps_cache="/var/cache/faya-spot/apps-$apps_version"
apps_release="https://github.com/togetherings-org/faya-spot/releases/download/apps-$apps_version"

# apps_installed: what's in the folder, as "release 2026-12-29" or "file <SHA-256>" (empty: nothing of ours).
apps_installed() { cat "$FAYA_ROOT$apps_dir/.faya-spot/installed" 2>/dev/null || true; }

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

# apps_install FILE LABEL: unpack a store and put it in place. LABEL is what .faya-spot/installed says.
apps_install() {
    rm -rf "$FAYA_ROOT${apps_new:?}" "$FAYA_ROOT${apps_old:?}"
    mkdir -p "$FAYA_ROOT$apps_new" "$(dirname "$FAYA_ROOT$apps_dir")"
    if ! python3 "$here/files/unpack-app-store.py" "$1" "$FAYA_ROOT$apps_new" "$2"; then
        rm -rf "$FAYA_ROOT${apps_new:?}"
        return 1
    fi
    if [[ -d $FAYA_ROOT$apps_dir ]]; then mv "$FAYA_ROOT$apps_dir" "$FAYA_ROOT$apps_old" || return 1; fi
    mv "$FAYA_ROOT$apps_new" "$FAYA_ROOT$apps_dir" || return 1
    rm -rf "$FAYA_ROOT${apps_old:?}"
    echo "  installed the app store in $apps_dir ($2)"
    FAYA_CHANGED=$((FAYA_CHANGED + 1))
}

if step_enabled APP_STORE; then
    if [[ ! $apps_version =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}(\.[0-9]+)?$ ]]; then
        echo "FAYA_APP_STORE_VERSION must be a release's date like 2026-12-29, not '$apps_version'." >&2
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
        # A store from a file on the box.
        apps_label="file $(sha256sum < "$FAYA_ROOT$apps_from" | cut -d' ' -f1)"
        if [[ "$(apps_installed)" != "$apps_label" ]] && apps_room 120; then
            apps_install "$FAYA_ROOT$apps_from" "$apps_label" || exit 1
        fi
    elif [[ "$(apps_installed)" != "release $apps_version" ]]; then
        # The release: its checksums, then the store, checked against them.
        apps_name="faya-spot-apps-$apps_version.tar"
        mkdir -p "$FAYA_ROOT$apps_cache"
        if apps_room 240 && apps_get SHA256SUMS && apps_get "$apps_name"; then
            apps_expected="$(awk -v f="$apps_name" '$2 == f { print $1 }' "$FAYA_ROOT$apps_cache/SHA256SUMS")"
            if [[ -z $apps_expected || "$(sha256sum < "$FAYA_ROOT$apps_cache/$apps_name" | cut -d' ' -f1)" != "$apps_expected" ]]; then
                rm -rf "$FAYA_ROOT${apps_cache:?}"
                echo "$apps_name from the app store's release doesn't match its checksum, so it was removed." >&2
                exit 1
            fi
            apps_install "$FAYA_ROOT$apps_cache/$apps_name" "release $apps_version" || exit 1
            rm -rf "$FAYA_ROOT${apps_cache%/*}"/apps-*
        fi
        rmdir "$FAYA_ROOT$apps_cache" 2>/dev/null || true
    fi

    if [[ -n "$(apps_installed)" ]]; then
        if put_file "$apps_nginx" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# The app store for phones (plans#27): the page at /apps/, and the F-Droid repository at /fdroid/repo.
location = /apps {
    return 302 /apps/;
}
location ^~ /apps/ {
    alias $apps_dir/page/;
    index index.html;
    expires -1;
}
# Someone who opens the repository's address in a browser gets the page.
location ~ ^/fdroid(/|/repo)?\$ {
    return 302 /apps/;
}
location = /fdroid/repo/ {
    return 302 /apps/;
}
location ^~ /fdroid/repo/ {
    alias $apps_dir/repo/;
    # nginx's own list of file types has no Android apps, though IIAB's does. Without the type, phones can't open them.
    default_type application/vnd.android.package-archive;
    # Phones ask for these first, to see whether there's anything new.
    location ~ ^/fdroid/repo/(entry\.jar|entry\.json|index-v2\.json)\$ {
        root /library/www/html;
        expires -1;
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
