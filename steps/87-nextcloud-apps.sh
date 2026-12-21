# Nextcloud's apps: which ones are on, and the order of its menu (#13). Sourced by install.sh.
# Switch: FAYA_NEXTCLOUD_APPS.
#
# - Hides apps that can't work on the box, with Nextcloud's own command, so their entries leave the
#   menu (their files stay). Office, for one, is only an overview page: opening documents needs a
#   separate document server (Collabora Online or ONLYOFFICE), which IIAB doesn't install.
#   Setting: FAYA_NEXTCLOUD_HIDE_APPS (app ids, "office" if unset).
# - Adds light apps that work offline, from Nextcloud's app store (so the internet is needed the
#   first time). Setting: FAYA_NEXTCLOUD_ADD_APPS.
# - Orders the menu for every account that hasn't arranged its own: FAYA_NEXTCLOUD_APP_ORDER, menu
#   ids in order, with faya_home for the Home link of 85-box-toolbar.sh. Nextcloud keeps a menu order
#   per account only, so a timer gives it to new accounts too, every 15 minutes
#   (files/nextcloud-app-order.php). People can still arrange their own menus, and those are kept.
# - Talk (spreed): chat works over the box's plain HTTP, but browsers only allow the camera and
#   microphone on HTTPS pages, so calls would fail. FAYA_NEXTCLOUD_TALK_CALLS=no (the default) sets
#   Talk's "who can start a call" to nobody; yes (or the step off) puts back the value it found.
# Turning the step off (or taking an app out of a setting) undoes what it did: the apps it hid come
# back, the apps it added are turned off, and accounts with our order go back to Nextcloud's.
# What it did is kept in /var/lib/faya-spot/nextcloud-hidden-apps, nextcloud-added-apps, and
# nextcloud-talk-start-calls.
# shellcheck shell=bash disable=SC2154 # $here is install.sh's folder

echo "Nextcloud's apps:"
nca_before=$FAYA_CHANGED
nca_occ=/library/www/nextcloud/occ
nca_hidden=/var/lib/faya-spot/nextcloud-hidden-apps
nca_added=/var/lib/faya-spot/nextcloud-added-apps
nca_script=/usr/local/share/faya-spot/nextcloud-app-order.php
nca_order_file=/etc/faya-spot/nextcloud-app-order.json
nca_unit=/etc/systemd/system/faya-spot-nextcloud-app-order
nca_hide="${FAYA_NEXTCLOUD_HIDE_APPS-office}"
nca_add="${FAYA_NEXTCLOUD_ADD_APPS-text spreed notes calendar contacts tables forms}"
nca_order="${FAYA_NEXTCLOUD_APP_ORDER-faya_home files mail spreed photos notes calendar contacts tables forms activity dashboard}"
nca_talk_saved=/var/lib/faya-spot/nextcloud-talk-start-calls
nca_talk_calls="${FAYA_NEXTCLOUD_TALK_CALLS:-no}"
if [[ ! $nca_talk_calls =~ ^(yes|no)$ ]]; then
    echo "FAYA_NEXTCLOUD_TALK_CALLS must be yes or no." >&2
    exit 1
fi

for app in $nca_hide $nca_add $nca_order; do
    if [[ ! $app =~ ^[a-z0-9_]+$ ]]; then
        echo "Nextcloud's app settings: '$app' isn't an app id." >&2
        exit 1
    fi
done
for app in $nca_hide; do
    if [[ $app =~ ^(files|settings|external|core)$ ]]; then
        echo "FAYA_NEXTCLOUD_HIDE_APPS: Nextcloud needs '$app'." >&2
        exit 1
    fi
done

# remember FILE APP / forget FILE APP: our lists of what this step changed.
nca_remember() {
    mkdir -p "$(dirname "$1")"
    grep -qx "$2" "$1" 2>/dev/null || echo "$2" >> "$1"
}
nca_forget() {
    sed -i "/^$2\$/d" "$1"
    if [[ ! -s $1 ]]; then rm -f "$1"; fi
}

if step_enabled NEXTCLOUD_APPS && [[ -n $nca_order ]]; then
    nca_timer_wanted=1
else
    nca_timer_wanted=0
fi

if [[ -n $FAYA_ROOT ]]; then
    echo "  (test mode: Nextcloud isn't here, so only our files)"
elif [[ ! -f $nca_occ ]]; then
    echo "  Nextcloud isn't installed here: skipped"
    nca_timer_wanted=0
else
    nca() { (cd "$(dirname "$nca_occ")" && sudo -u www-data php occ "$@"); }
    nca_enabled=" $(nca app:list --enabled --output=json 2>/dev/null \
        | python3 -c 'import json, sys; print(" ".join(json.load(sys.stdin).get("enabled", {})))' || true) "
    if step_enabled NEXTCLOUD_APPS; then
        nca_want_hidden=" $nca_hide "
        nca_want_added=" $nca_add "
    else
        nca_want_hidden=" "
        nca_want_added=" "
    fi
    nca_changed=0

    # Hidden apps: back on when no longer to be hidden, off when on.
    if [[ -f $nca_hidden ]]; then
        mapfile -t nca_list < "$nca_hidden"
        for app in "${nca_list[@]}"; do
            if [[ $nca_want_hidden != *" $app "* ]]; then
                nca app:enable "$app" >/dev/null 2>&1 && echo "  turned $app back on"
                nca_forget "$nca_hidden" "$app"
                nca_changed=1
            fi
        done
    fi
    for app in $nca_want_hidden; do
        if [[ $nca_enabled == *" $app "* ]]; then
            nca app:disable "$app" >/dev/null
            nca_remember "$nca_hidden" "$app"
            echo "  turned $app off"
            nca_changed=1
        fi
    done

    # Added apps: off when no longer wanted, on (installed if need be) when wanted. Apps that were
    # already on are left alone, also later.
    if [[ -f $nca_added ]]; then
        mapfile -t nca_list < "$nca_added"
        for app in "${nca_list[@]}"; do
            if [[ $nca_want_added != *" $app "* ]]; then
                nca app:disable "$app" >/dev/null 2>&1 && echo "  turned $app off (added by us)"
                nca_forget "$nca_added" "$app"
                nca_changed=1
            fi
        done
    fi
    for app in $nca_want_added; do
        if [[ $nca_enabled != *" $app "* ]]; then
            if [[ -d $(dirname "$nca_occ")/apps/$app ]]; then
                nca app:enable "$app" >/dev/null
                echo "  turned $app on"
            elif nca app:install "$app" >/dev/null 2>&1; then
                echo "  installed $app from Nextcloud's app store"
            else
                echo "  couldn't install $app (Nextcloud's app store needs the internet): skipped" >&2
                continue
            fi
            nca_remember "$nca_added" "$app"
            nca_changed=1
        fi
    done

    # Talk's calls: off (nobody may start one) unless wanted; the value found first is kept.
    nca_enabled_now=" $(nca app:list --enabled --output=json 2>/dev/null \
        | python3 -c 'import json, sys; print(" ".join(json.load(sys.stdin).get("enabled", {})))' || true) "
    if step_enabled NEXTCLOUD_APPS && [[ $nca_talk_calls == no && $nca_enabled_now == *" spreed "* ]]; then
        nca_calls="$(nca config:app:get spreed start_calls 2>/dev/null || true)"
        if [[ $nca_calls != 3 ]]; then
            if [[ ! -f $nca_talk_saved ]]; then
                mkdir -p "$(dirname "$nca_talk_saved")"
                echo "${nca_calls:-unset}" > "$nca_talk_saved"
            fi
            nca config:app:set spreed start_calls --value=3 >/dev/null
            echo "  turned off calls in Talk"
            nca_changed=1
        fi
    elif [[ -f $nca_talk_saved ]]; then
        nca_calls_before="$(cat "$nca_talk_saved")"
        if [[ $nca_calls_before == unset ]]; then
            nca config:app:delete spreed start_calls >/dev/null 2>&1 || true
        else
            nca config:app:set spreed start_calls --value="$nca_calls_before" >/dev/null 2>&1 || true
        fi
        rm -f "$nca_talk_saved"
        echo "  put back Talk's calls setting"
        nca_changed=1
    fi

    # The menu order: ids for each account's "apporder", with our Home link's id for faya_home.
    nca_home_id="$(nca config:app:get external sites 2>/dev/null | python3 -c '
import json, sys
try:
    sites = json.load(sys.stdin)
except ValueError:
    sites = {}
for site in sites.values():
    if site.get("type") == "link" and site.get("url") == "/home/":
        print("external_index%s" % site["id"])
        break
' || true)"
    nca_previous='[]'
    if [[ -f $nca_order_file ]]; then
        nca_previous="$(python3 -c '
import json, sys
s = json.load(open(sys.argv[1]))
print(json.dumps(([s["order"]] if s.get("order") else []) + s.get("previous", [])[:9]))
' "$nca_order_file")"
    fi
    nca_order_json="$(python3 -c '
import json, sys
order, home, timer = sys.argv[1].split(), sys.argv[2], sys.argv[3] == "1"
value = {}
for app in order:
    if app == "faya_home":
        if home:
            value[home] = {"order": len(value)}  # no "app", so it is never the page after sign-in
    else:
        value[app] = {"order": len(value), "app": app}
print(json.dumps(value if timer else None))
' "$nca_order" "$nca_home_id" "$nca_timer_wanted")"
    nca_old_order="null"
    if [[ -f $nca_order_file ]]; then
        nca_old_order="$(python3 -c 'import json, sys; print(json.dumps(json.load(open(sys.argv[1])).get("order")))' "$nca_order_file")"
    fi
    if [[ $nca_order_json != "$nca_old_order" ]]; then
        mkdir -p "$(dirname "$nca_order_file")"
        printf '{"order": %s, "previous": %s}\n' "$nca_order_json" "$nca_previous" > "$nca_order_file.new"
        chown root:www-data "$nca_order_file.new"
        chmod 640 "$nca_order_file.new"
        mv "$nca_order_file.new" "$nca_order_file"
    fi
    if [[ -f $nca_order_file && -f $nca_script ]] || [[ $nca_timer_wanted -eq 1 ]]; then
        if [[ $nca_timer_wanted -eq 1 ]]; then
            # The script must be there before its first run.
            if put_file "$nca_script" 644 < "$here/files/nextcloud-app-order.php"; then :; fi
        fi
        nca_accounts="$(sudo -u www-data php -f "$nca_script" "$(dirname "$nca_occ")" "$nca_order_file" 2>&1 | tail -n 1)"
        if [[ $nca_accounts =~ ^[0-9]+$ ]]; then
            if [[ $nca_accounts -gt 0 ]]; then
                echo "  menu order updated for $nca_accounts account(s)"
                nca_changed=1
            fi
        else
            echo "  couldn't set the menu order: $nca_accounts" >&2
        fi
    fi
    if [[ $nca_timer_wanted -eq 0 ]]; then
        rm -f "$nca_order_file"
    fi

    if [[ $nca_changed -eq 1 ]]; then FAYA_CHANGED=$((FAYA_CHANGED + 1)); fi
fi

# Our files and the timer that gives the order to new accounts.
nca_units_changed=0
if [[ $nca_timer_wanted -eq 1 ]]; then
    put_file "$nca_script" 644 < "$here/files/nextcloud-app-order.php" || true
    if put_file "$nca_unit.service" 644 <<EOF; then nca_units_changed=1; fi
# Faya Spot: Nextcloud's menu order for new accounts (steps/87-nextcloud-apps.sh).
[Unit]
Description=Faya Spot: Nextcloud's menu order for new accounts
After=mariadb.service

[Service]
Type=oneshot
User=www-data
ExecStart=/usr/bin/php -f $nca_script /library/www/nextcloud $nca_order_file
EOF
    if put_file "$nca_unit.timer" 644 <<'EOF'; then nca_units_changed=1; fi
# Faya Spot: Nextcloud's menu order for new accounts (steps/87-nextcloud-apps.sh).
[Unit]
Description=Faya Spot: Nextcloud's menu order for new accounts, every 15 minutes

[Timer]
OnBootSec=5min
OnUnitActiveSec=15min

[Install]
WantedBy=timers.target
EOF
    if [[ $nca_units_changed -eq 1 ]]; then reload_systemd; fi
    if [[ -z $FAYA_ROOT ]] && ! systemctl is-enabled -q faya-spot-nextcloud-app-order.timer; then
        systemctl enable -q --now faya-spot-nextcloud-app-order.timer
        echo "  started the timer for new accounts"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
    fi
else
    if [[ -z $FAYA_ROOT ]] && systemctl is-enabled -q faya-spot-nextcloud-app-order.timer 2>/dev/null; then
        systemctl disable -q --now faya-spot-nextcloud-app-order.timer
        echo "  stopped the timer for new accounts"
    fi
    if remove_file "$nca_unit.timer"; then nca_units_changed=1; fi
    if remove_file "$nca_unit.service"; then nca_units_changed=1; fi
    remove_file "$nca_script" || true
    if [[ $nca_units_changed -eq 1 ]]; then reload_systemd; fi
fi
if [[ $FAYA_CHANGED -eq $nca_before ]]; then echo "  up to date"; fi
