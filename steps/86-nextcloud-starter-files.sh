# New Nextcloud accounts start empty (#16). Sourced by install.sh. Switch: FAYA_NEXTCLOUD_STARTER_FILES.
#
# Nextcloud gives each new account its own copy of its sample files (core/skeleton: a manual, an intro
# video, sample documents and photos, and a Templates folder), about 63 MB each: over 12 GB for 200
# learners. This sets its skeletondirectory and templatedirectory to empty, with Nextcloud's own
# command, so new accounts start with no files. Accounts that already have the files keep them.
# Turning it off puts back what those settings were (kept in /var/lib/faya-spot/nextcloud-starter-files/).
# shellcheck shell=bash

echo "Nextcloud's starter files:"
ncs_before=$FAYA_CHANGED
ncs_folder=/library/www/nextcloud
ncs_kept=/var/lib/faya-spot/nextcloud-starter-files

ncs() { (cd "$ncs_folder" && sudo -u www-data php occ "$@"); }

if [[ -n $FAYA_ROOT ]]; then
    echo "  test mode: Nextcloud's settings are left alone"
elif [[ ! -f $ncs_folder/occ ]]; then
    echo "  Nextcloud isn't installed here: skipped"
elif step_enabled NEXTCLOUD_STARTER_FILES; then
    for key in skeletondirectory templatedirectory; do
        # "set" means it had a value, kept in the file; "unset" means Nextcloud used its own default.
        if value="$(ncs config:system:get "$key" 2>/dev/null)"; then had="set"; else had="unset"; fi
        if [[ $had == unset || -n $value ]]; then
            mkdir -p "$ncs_kept"
            if [[ ! -f $ncs_kept/$key ]]; then
                if [[ $had == set ]]; then printf '%s\n' "$value" > "$ncs_kept/$key"; else echo "(unset)" > "$ncs_kept/$key"; fi
            fi
            ncs config:system:set "$key" --value="" >/dev/null
            echo "  new accounts get no $key files"
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
        fi
    done
else
    for key in skeletondirectory templatedirectory; do
        [[ -f $ncs_kept/$key ]] || continue
        value="$(cat "$ncs_kept/$key")"
        if [[ $value == "(unset)" ]]; then
            ncs config:system:delete "$key" >/dev/null
        else
            ncs config:system:set "$key" --value="$value" >/dev/null
        fi
        rm -f "$ncs_kept/$key"
        echo "  put back Nextcloud's $key setting"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
    done
    rmdir "$ncs_kept" 2>/dev/null || true
fi
if [[ $FAYA_CHANGED -eq $ncs_before ]]; then echo "  up to date"; fi
