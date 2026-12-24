# Kolibri's dark theme (#33). Sourced by install.sh. Switch: FAYA_KOLIBRI_DARK_THEME.
#
# Installs a pinned release of our Kolibri plugin (github.com/togetherings-org/kolibri-dark-theme), one small file
# checked against the release's SHA256SUMS. It adds a Theme page to Kolibri's side menu, with Auto, Light, and Dark,
# kept with each person's account. Kolibri's own files stay as they are.
#
# - The download (about 20 KB) goes to /var/cache/faya-spot/kolibri-dark-theme-<version>, and is removed once
#   installed. A box without internet can be given the release's two files in that folder first. When it can't be
#   downloaded, the step says so and leaves things as they are, so the rest of the recipe still runs.
# - An admin who turns the plugin off in Kolibri keeps it off: the step only turns it on when it's new on the box.
# Turning the step off removes the plugin. People's choices stay in Kolibri's database, for if it comes back.
#
# Setting: FAYA_KOLIBRI_DARK_THEME_VERSION (a release, 0.1.2 if unset).
# shellcheck shell=bash

echo "Kolibri's dark theme:"
kdt_version="${FAYA_KOLIBRI_DARK_THEME_VERSION:-0.1.2}"
kdt_home=/library/kolibri
kdt_cache="/var/cache/faya-spot/kolibri-dark-theme-$kdt_version"
kdt_wheel="kolibri_dark_theme-$kdt_version-py3-none-any.whl"
kdt_release="https://github.com/togetherings-org/kolibri-dark-theme/releases/download/v$kdt_version"
kdt_done=/var/lib/faya-spot/kolibri-dark-theme # the version whose setup was finished

kdt_k() { runuser -u kolibri -- env KOLIBRI_HOME="$kdt_home" kolibri "$@"; }

# kdt_installed: the version in Kolibri's Python, or nothing.
kdt_installed() {
    python3 -c 'import importlib.metadata as m; print(m.version("kolibri-dark-theme"))' 2>/dev/null || true
}

# kdt_listed LIST: whether the plugin is in INSTALLED_PLUGINS (on) or DISABLED_PLUGINS (turned off).
kdt_listed() {
    python3 -c 'import json, sys; sys.exit("kolibri_dark_theme" not in json.load(open(sys.argv[1])).get(sys.argv[2], []))' \
        "$kdt_home/plugins.json" "$1" 2>/dev/null
}

# kdt_get FILE: a file from the release into the cache, unless it's already there. False if it can't.
kdt_get() {
    [[ -f $kdt_cache/$1 ]] && return
    mkdir -p "$kdt_cache"
    if ! curl -fsSL --connect-timeout 20 --max-time 120 --retry 3 -o "$kdt_cache/$1.part" "$kdt_release/$1"; then
        rm -f "$kdt_cache/$1.part"
        rmdir "$kdt_cache" 2>/dev/null || true
        echo "  couldn't download $1, skipped. Check the internet, then run this again." >&2
        return 1
    fi
    mv "$kdt_cache/$1.part" "$kdt_cache/$1"
}

if [[ -n $FAYA_ROOT ]]; then
    echo "  (test mode: no Kolibri to add the dark theme to)"
elif ! systemctl cat kolibri.service >/dev/null 2>&1; then
    echo "  Kolibri isn't installed here: skipped"
elif step_enabled KOLIBRI_DARK_THEME; then
    if [[ ! $kdt_version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "FAYA_KOLIBRI_DARK_THEME_VERSION must be a release number like 0.1.2, not '$kdt_version'." >&2
        exit 1
    fi
    kdt_was="$(kdt_installed)"
    if [[ $kdt_was == "$kdt_version" && "$(cat "$kdt_done" 2>/dev/null)" == "$kdt_version" ]]; then
        echo "  up to date ($kdt_version)"
    elif [[ $kdt_was == "$kdt_version" ]] || { kdt_get SHA256SUMS && kdt_get "$kdt_wheel"; }; then
        if [[ $kdt_was != "$kdt_version" ]]; then
            kdt_sum="$(awk -v f="$kdt_wheel" '$2 == f { print $1 }' "$kdt_cache/SHA256SUMS")"
            if [[ -z $kdt_sum || "$(sha256sum < "$kdt_cache/$kdt_wheel" | cut -d' ' -f1)" != "$kdt_sum" ]]; then
                rm -rf "${kdt_cache:?}"
                echo "$kdt_wheel doesn't match its release's checksum, so it was removed." >&2
                exit 1
            fi
            pip3 install -q --break-system-packages --root-user-action=ignore --no-deps --no-index --no-cache-dir "$kdt_cache/$kdt_wheel"
            rm -rf /var/cache/faya-spot/kolibri-dark-theme-*
            echo "  installed the dark theme $kdt_version"
        fi
        if [[ -z $kdt_was ]] || ! { kdt_listed INSTALLED_PLUGINS || kdt_listed DISABLED_PLUGINS; }; then
            kdt_k plugin enable kolibri_dark_theme >/dev/null 2>&1
            echo "  turned it on"
        fi
        if kdt_listed INSTALLED_PLUGINS; then
            kdt_k manage migrate --noinput >/dev/null 2>&1 # its table, for people's choices
        else
            echo "  it's turned off in Kolibri: left off"
        fi
        mkdir -p "$(dirname "$kdt_done")"
        echo "$kdt_version" > "$kdt_done"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
        if systemctl is-enabled -q kolibri 2>/dev/null; then restart_service kolibri; fi
    fi
else
    if [[ -n "$(kdt_installed)" ]]; then
        kdt_k plugin disable kolibri_dark_theme >/dev/null 2>&1 || true
        pip3 uninstall -q -y --break-system-packages --root-user-action=ignore kolibri-dark-theme
        echo "  removed it (people's choices stay in Kolibri's database)"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
        if systemctl is-enabled -q kolibri 2>/dev/null; then restart_service kolibri; fi
    else
        echo "  turned off"
    fi
    rm -rf "$kdt_done" /var/cache/faya-spot/kolibri-dark-theme-*
fi
