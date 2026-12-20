# Nextcloud: hide apps that can't work on the box (plans#29). Sourced by install.sh.
# Switch: FAYA_NEXTCLOUD_APPS.
#
# IIAB's Nextcloud comes with apps whose menu entries lead nowhere offline. Office, for one, is
# only an overview page: opening documents needs a separate document server (Collabora Online or
# ONLYOFFICE), which IIAB doesn't install. This turns such apps off with Nextcloud's own command,
# so their entries leave Nextcloud's menu; their files stay, and turning the step off (or taking an
# app out of the setting) turns them back on.
# Setting: FAYA_NEXTCLOUD_HIDE_APPS (app ids, "office" if unset). The ones this step turned off are
# kept in /var/lib/faya-spot/nextcloud-hidden-apps.
# shellcheck shell=bash

echo "Nextcloud's apps:"
nca_occ=/library/www/nextcloud/occ
nca_saved=/var/lib/faya-spot/nextcloud-hidden-apps
nca_hide="${FAYA_NEXTCLOUD_HIDE_APPS-office}"

if [[ -n $FAYA_ROOT ]]; then
    echo "  (test mode: Nextcloud isn't here, skipped)"
elif [[ ! -f $nca_occ ]]; then
    echo "  Nextcloud isn't installed here: skipped"
else
    for app in $nca_hide; do
        if [[ ! $app =~ ^[a-z0-9_]+$ ]] || [[ $app =~ ^(files|settings|external|core)$ ]]; then
            echo "FAYA_NEXTCLOUD_HIDE_APPS: '$app' isn't an app this step can turn off." >&2
            exit 1
        fi
    done
    nca() { (cd "$(dirname "$nca_occ")" && sudo -u www-data php occ "$@"); }
    nca_enabled="$(nca app:list --enabled --output=json 2>/dev/null \
        | python3 -c 'import json, sys; print(" ".join(json.load(sys.stdin).get("enabled", {})))' || true)"
    if step_enabled NEXTCLOUD_APPS; then nca_want=" $nca_hide "; else nca_want=" "; fi
    nca_changed=0
    # Back on: apps this step turned off that are no longer to be hidden.
    if [[ -f $nca_saved ]]; then
        mapfile -t nca_saved_apps < "$nca_saved"
        for app in "${nca_saved_apps[@]}"; do
            if [[ $nca_want != *" $app "* ]]; then
                nca app:enable "$app" >/dev/null 2>&1 && echo "  turned $app back on"
                sed -i "/^$app\$/d" "$nca_saved"
                nca_changed=1
            fi
        done
    fi
    # Off: apps to hide that are on.
    for app in $nca_want; do
        if [[ " $nca_enabled " == *" $app "* ]]; then
            nca app:disable "$app" >/dev/null
            mkdir -p "$(dirname "$nca_saved")"
            grep -qx "$app" "$nca_saved" 2>/dev/null || echo "$app" >> "$nca_saved"
            echo "  turned $app off"
            nca_changed=1
        fi
    done
    if [[ -f $nca_saved && ! -s $nca_saved ]]; then rm -f "$nca_saved"; fi
    if [[ $nca_changed -eq 1 ]]; then
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
    else
        echo "  up to date"
    fi
fi
