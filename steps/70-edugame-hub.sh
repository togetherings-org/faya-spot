# The Edugame Hub in Kolibri (#18, edugame-hub#30). Sourced by install.sh. Switch: FAYA_EDUGAME_HUB.
#
# Installs a pinned release of the Edugame Hub's Kolibri plugin with the hub's own installer, from
# its offline bundle (all its Python packages, checked against the release's SHA256SUMS), so every
# box gets exactly the same thing. Then it adds the release's Server Games (Wiki BLAZE and Smoke
# Signals) to the games page, and points Wiki BLAZE at the Wikipedia for Schools file Kiwix
# already serves, unless an administrator has chosen another one on the Setup page.
#
# The plugin goes into Kolibri's Python, as the hub's installer always does; IIAB's files stay as
# they are. Downloads go to /var/cache/faya-spot/edugame-hub-<version> and are removed once
# installed, except the small SHA256SUMS, kept as the record of the release. A box without
# internet can be given the release's files in that folder first. Turning the step off removes
# the plugin and our games; results stay in Kolibri's database.
#
# Settings: FAYA_EDUGAME_HUB_VERSION (a release, 0.3.1 if unset), and FAYA_WIKI_BLAZE_ZIM (the
# Wikipedia file; the newest wikipedia_en_for-schools*.zim in IIAB's ZIM folder if unset).
# shellcheck shell=bash

echo "The Edugame Hub in Kolibri:"
hub_version="${FAYA_EDUGAME_HUB_VERSION:-0.3.1}"
hub_kolibri_home=/library/kolibri
hub_games="$hub_kolibri_home/edugame_hub/games"
hub_cache="/var/cache/faya-spot/edugame-hub-$hub_version"
hub_uninstaller=/usr/local/lib/faya-spot/edugame-hub-install.sh
hub_release="https://github.com/togetherings-org/edugame-hub/releases/download/v$hub_version"

# hub_installed: the version of the plugin in Kolibri's Python, if it's there and enabled.
hub_installed() {
    grep -q '"edugame_hub"' "$hub_kolibri_home/plugins.json" 2>/dev/null || return 0
    python3 -c 'import importlib.metadata as m; print(m.version("edugame-hub"))' 2>/dev/null || true
}

# hub_get FILE: a file from the release into the cache, unless it's already there.
hub_get() {
    [[ -f $hub_cache/$1 ]] && return
    mkdir -p "$(dirname "$hub_cache/$1")"
    echo "  downloading $(basename "$1")"
    curl -fsSL --retry 3 -o "$hub_cache/$1.part" "$hub_release/$(basename "$1")"
    mv "$hub_cache/$1.part" "$hub_cache/$1"
}

if [[ -n $FAYA_ROOT ]]; then
    echo "  (test mode: Kolibri isn't here, skipped)"
elif ! systemctl cat kolibri.service >/dev/null 2>&1; then
    echo "  Kolibri isn't installed here: skipped"
elif step_enabled EDUGAME_HUB; then
    if [[ ! $hub_version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "FAYA_EDUGAME_HUB_VERSION must be a release number like 0.3.1, not '$hub_version'." >&2
        exit 1
    fi
    hub_changed=0
    hub_restarted=0

    # The release's checksums, then the files we need from it, checked against them.
    hub_get SHA256SUMS
    hub_bundle="edugame-hub-kolibri-$hub_version.tar.gz"
    hub_files=()
    [[ "$(hub_installed)" == "$hub_version" ]] || hub_files+=("$hub_bundle")
    # A game can change in a new release of the hub and keep its own version, and so its file name, so
    # compare the files, not only their names.
    while read -r sum game; do
        installed="$hub_games/$(basename "$game")"
        [[ -f $installed && "$(sha256sum < "$installed" | cut -d' ' -f1)" == "$sum" ]] || hub_files+=("$game")
    done < <(sed -n 's|^\([0-9a-f]\{64\}\)  \(games/org\.togetherings\.[a-z0-9-]*-[0-9.]*\.zip\)$|\1 \2|p' "$hub_cache/SHA256SUMS")
    for file in "${hub_files[@]}"; do
        hub_get "$file"
    done
    for file in "${hub_files[@]}"; do
        expected="$(awk -v f="$file" '{ name = $2; sub(/^\.\//, "", name) } name == f { print $1 }' "$hub_cache/SHA256SUMS")"
        if [[ -z $expected || "$(sha256sum < "$hub_cache/$file" | cut -d' ' -f1)" != "$expected" ]]; then
            rm -f "${hub_cache:?}/$file"
            echo "$file from the Edugame Hub's release doesn't match its checksum, so it was removed." >&2
            exit 1
        fi
    done

    # The plugin, with the hub's own installer from the bundle.
    if [[ "$(hub_installed)" != "$hub_version" ]]; then
        echo "  installing Edugame Hub $hub_version (this takes a few minutes)"
        hub_unpacked="$hub_cache/edugame-hub-kolibri-$hub_version"
        rm -rf "$hub_unpacked"
        tar xzf "$hub_cache/$hub_bundle" -C "$hub_cache"
        (cd "$hub_unpacked" && ./install.sh --bundle "$hub_unpacked" --home "$hub_kolibri_home") \
            | sed 's/^/    /'
        [[ "$(hub_installed)" == "$hub_version" ]] || {
            echo "The Edugame Hub didn't install; see the messages above." >&2
            exit 1
        }
        install -D -m 755 "$hub_unpacked/install.sh" "$hub_uninstaller"
        rm -rf "$hub_unpacked" "${hub_cache:?}/$hub_bundle"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
        hub_changed=1
        hub_restarted=1
    fi

    # The release's Server Games, on the games page.
    for file in "${hub_files[@]}"; do
        [[ $file == games/* ]] || continue
        install -D -m 644 -o kolibri "$hub_cache/$file" "$hub_games/$(basename "$file")"
        rm -f "${hub_cache:?}/$file"
        echo "  put $(basename "$file") on the games page"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
        hub_changed=1
    done

    # Wiki BLAZE's Wikipedia file, unless one is chosen already (on the Setup page, or before).
    hub_zim="${FAYA_WIKI_BLAZE_ZIM:-}"
    if [[ -z $hub_zim ]]; then
        # The newest by name (the date is in the name); the shell lists matches in order.
        for f in /library/zims/content/wikipedia_en_for-schools*.zim; do
            if [[ -e $f ]]; then hub_zim="$f"; fi
        done
    fi
    hub_sources="$hub_kolibri_home/edugame_hub/data_sources.json"
    if [[ -n $hub_zim ]] && ! grep -q '"wikipedia"' "$hub_sources" 2>/dev/null; then
        if [[ ! -f $hub_zim ]]; then
            echo "FAYA_WIKI_BLAZE_ZIM is '$hub_zim', but there's no such file." >&2
            exit 1
        fi
        runuser -u kolibri -- python3 - "$hub_sources" "$hub_zim" <<'EOF'
import json, os, sys
path, zim = sys.argv[1], sys.argv[2]
try:
    with open(path) as f:
        sources = json.load(f) or {}
except (OSError, ValueError):
    sources = {}
sources["wikipedia"] = zim
with open(path + ".tmp", "w") as f:
    json.dump(sources, f, indent=1)
os.replace(path + ".tmp", path)
EOF
        echo "  Wiki BLAZE uses $hub_zim"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
        hub_changed=1
    elif [[ -z $hub_zim ]]; then
        echo "  no Wikipedia for Schools file in /library/zims/content: choose one for Wiki BLAZE on the Setup page"
    fi

    # The hub's installer restarts Kolibri itself; otherwise restart it for new games or settings.
    if [[ $hub_changed -eq 0 ]]; then
        echo "  up to date ($hub_version)"
    elif [[ $hub_restarted -eq 0 ]]; then
        restart_service kolibri
    fi
else
    hub_removed=0
    if [[ -n "$(hub_installed)" && -x $hub_uninstaller ]]; then
        "$hub_uninstaller" --uninstall --home "$hub_kolibri_home" | sed 's/^/    /'
        echo "  removed the Edugame Hub plugin (results stay in Kolibri's database)"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
        hub_removed=1
    fi
    for zip in "$hub_games"/org.togetherings.*.zip; do
        [[ -f $zip ]] || continue
        rm -f "$zip"
        echo "  removed $(basename "$zip")"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
        hub_removed=1
    done
    if remove_file "$hub_uninstaller"; then hub_removed=1; fi
    rm -rf /var/cache/faya-spot/edugame-hub-*
    if [[ $hub_removed -eq 0 ]]; then echo "  turned off"; fi
fi
