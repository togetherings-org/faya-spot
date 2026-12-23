# Restart services that crash (plans#22). Sourced by install.sh. Switch: FAYA_RESTART.
#
# Some of IIAB's services stay down if they crash or fail to start, for example after a power
# cut leaves something half-written: Kolibri, Calibre-Web, and the hotspot among them. For each one below,
# our own small settings file beside IIAB's unit
# (/etc/systemd/system/<service>.service.d/faya-spot-restart.conf) tells systemd to try again
# after 5 seconds, up to 5 times in 5 minutes. IIAB's unit files stay as they are. Services
# that aren't on this box are skipped.
# shellcheck shell=bash

echo "Restarting services that crash:"
restart_changed=0

# IIAB's services that don't restart by themselves (kiwix-serve only restarts after a crash
# signal, not after an error). The hotspot (hostapd) is handled below.
restart_services=(
    kolibri
    calibre-web
    kiwix-serve
    uwsgi-app@captiveportal
    iiab-cmdsrv
    avahi-daemon
    postgresql-iiab
    mongodb
)

for svc in "${restart_services[@]}"; do
    dropin="/etc/systemd/system/$svc.service.d/faya-spot-restart.conf"
    if step_enabled RESTART && { [[ -n $FAYA_ROOT ]] || systemctl cat "$svc.service" >/dev/null 2>&1; }; then
        if put_file "$dropin" 644 <<'EOF'
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# Start the service again if it crashes or fails to start (plans#22).
[Unit]
StartLimitIntervalSec=300
StartLimitBurst=5

[Service]
Restart=on-failure
RestartSec=5s
EOF
        then
            restart_changed=1
        fi
    elif remove_file "$dropin"; then
        rmdir "$(dirname "$FAYA_ROOT$dropin")" 2>/dev/null || true
        restart_changed=1
    fi
done

# The hotspot (hostapd). After a crash, the Wi-Fi chip keeps the old hotspot running, so a new
# hostapd can't set the channel ("Device or resource busy"), gives up, and exits as if all were
# well. Found on the test Pi (plans#22). So before each start, take the hotspot's interface down
# (hostapd brings it up again), and restart hostapd even after a clean exit, unless it was stopped
# on purpose.
hostapd_dropin=/etc/systemd/system/hostapd.service.d/faya-spot-restart.conf
hostapd_iface="$(sed -n 's/^interface=//p' "$FAYA_ROOT/etc/hostapd/hostapd.conf" 2>/dev/null | tail -n 1 || true)"
hostapd_iface="${hostapd_iface:-wlan0}"
if step_enabled RESTART && { [[ -n $FAYA_ROOT ]] || systemctl cat hostapd.service >/dev/null 2>&1; }; then
    if put_file "$hostapd_dropin" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# Start the hotspot again if it crashes or stops by itself (plans#22).
[Unit]
StartLimitIntervalSec=300
StartLimitBurst=5

[Service]
ExecStartPre=-/sbin/ip link set $hostapd_iface down
Restart=always
RestartSec=5s
EOF
    then
        restart_changed=1
    fi
elif remove_file "$hostapd_dropin"; then
    rmdir "$(dirname "$FAYA_ROOT$hostapd_dropin")" 2>/dev/null || true
    restart_changed=1
fi

if [[ $restart_changed -eq 1 ]]; then
    reload_systemd
elif step_enabled RESTART; then
    echo "  up to date"
else
    echo "  turned off"
fi
