# Nextcloud's background jobs, every 5 minutes (#16). Sourced by install.sh.
# Switch: FAYA_NEXTCLOUD_JOBS.
#
# Nextcloud empties its trash, sends reminders, and checks for new email in background jobs. IIAB
# leaves it in "AJAX" mode, where jobs only run while someone has a page open. This runs its cron.php
# on a timer of ours and tells Nextcloud so, the way its admin manual describes. Turning it off puts
# back the mode it had (kept in /var/lib/faya-spot/nextcloud-jobs-mode).
# shellcheck shell=bash

echo "Nextcloud's background jobs:"
ncj_before=$FAYA_CHANGED
ncj_folder=/library/www/nextcloud
ncj_unit=/etc/systemd/system/faya-spot-nextcloud-jobs
ncj_mode_file=/var/lib/faya-spot/nextcloud-jobs-mode
ncj_units_changed=0

ncj() { (cd "$ncj_folder" && sudo -u www-data php occ "$@"); }

if step_enabled NEXTCLOUD_JOBS && [[ -n $FAYA_ROOT || -f $ncj_folder/occ ]]; then
    if put_file "$ncj_unit.service" 644 <<EOF; then ncj_units_changed=1; fi
# Faya Spot: Nextcloud's background jobs (steps/86-nextcloud-jobs.sh).
[Unit]
Description=Faya Spot: Nextcloud's background jobs
After=postgresql.service mariadb.service

[Service]
Type=oneshot
User=www-data
ExecStart=/usr/bin/php -f $ncj_folder/cron.php
# People's pages come first.
Nice=10
IOSchedulingClass=idle
EOF
    if put_file "$ncj_unit.timer" 644 <<'EOF'; then ncj_units_changed=1; fi
# Faya Spot: Nextcloud's background jobs (steps/86-nextcloud-jobs.sh).
[Unit]
Description=Faya Spot: Nextcloud's background jobs, every 5 minutes

[Timer]
OnBootSec=3min
OnUnitActiveSec=5min

[Install]
WantedBy=timers.target
EOF
    if [[ $ncj_units_changed -eq 1 ]]; then reload_systemd; fi
    if [[ -z $FAYA_ROOT ]]; then
        if ! systemctl is-enabled -q faya-spot-nextcloud-jobs.timer 2>/dev/null; then
            systemctl enable -q --now faya-spot-nextcloud-jobs.timer
            echo "  started the timer"
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
        elif [[ $ncj_units_changed -eq 1 ]]; then
            systemctl restart faya-spot-nextcloud-jobs.timer
        fi
        ncj_mode="$(ncj config:app:get core backgroundjobs_mode 2>/dev/null || true)"
        if [[ $ncj_mode != cron ]]; then
            mkdir -p "$(dirname "$ncj_mode_file")"
            [[ -f $ncj_mode_file ]] || echo "${ncj_mode:-ajax}" > "$ncj_mode_file"
            ncj background:cron >/dev/null
            echo "  Nextcloud now expects them from the timer"
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
        fi
    fi
elif step_enabled NEXTCLOUD_JOBS; then
    echo "  Nextcloud isn't installed here: skipped"
else
    if [[ -z $FAYA_ROOT ]] && systemctl is-enabled -q faya-spot-nextcloud-jobs.timer 2>/dev/null; then
        systemctl disable -q --now faya-spot-nextcloud-jobs.timer
    fi
    if remove_file "$ncj_unit.timer"; then ncj_units_changed=1; fi
    if remove_file "$ncj_unit.service"; then ncj_units_changed=1; fi
    if [[ $ncj_units_changed -eq 1 ]]; then reload_systemd; fi
    if [[ -z $FAYA_ROOT && -f $ncj_mode_file ]]; then
        ncj_mode="$(cat "$ncj_mode_file")"
        case $ncj_mode in ajax | webcron) ncj "background:$ncj_mode" >/dev/null || true ;; esac
        rm -f "$ncj_mode_file"
        echo "  put Nextcloud back to its $ncj_mode mode"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
    fi
fi
if [[ $FAYA_CHANGED -eq $ncj_before ]]; then echo "  up to date"; fi
