# Set the clock from visitors' devices (plans#22). Sourced by install.sh. Switch: FAYA_TIME_FROM_DEVICES.
#
# A Pi with no clock board starts after a power cut from the time it last saved (Raspberry Pi OS
# saves it every 5 minutes), so it's behind by however long the power was off. This adds:
# - our helper (/usr/local/lib/faya-spot/time-from-devices.py, from files/), run by our own unit
#   (faya-spot-time.service) as a plain user allowed only to set the clock. How it decides is
#   explained at the top of the helper.
# - our own nginx file (/etc/nginx/conf.d/faya-spot-time.conf), which passes /faya-time to the
#   helper and adds a small script to the IIAB home page that sends the visitor's time there.
#   IIAB's own pages stay as they are on disk: nginx adds the script as it sends the page.
# The settings below go into the unit; see settings.example.conf.
# shellcheck shell=bash

echo "Setting the clock from visitors' devices:"
time_helper=/usr/local/lib/faya-spot/time-from-devices.py
time_unit=/etc/systemd/system/faya-spot-time.service
time_nginx=/etc/nginx/conf.d/faya-spot-time.conf
time_changed=0
time_nginx_changed=0

if step_enabled TIME_FROM_DEVICES; then
    # Each number, checked here so a typo stops the recipe instead of the helper.
    time_settings=""
    for name in DEVICES_TO_SET:2 DEVICES_TO_CORRECT:3 CHECK_DEVICES:10 CHECK_MINUTES:60 \
        AGREE_MINUTES:2 CORRECT_MINUTES:5; do
        var="FAYA_TIME_${name%%:*}"
        value="${!var:-${name#*:}}"
        if [[ ! $value =~ ^[0-9]+$ ]]; then
            echo "$var must be a whole number, 0 or more, not '$value'." >&2
            exit 1
        fi
        time_settings+="Environment=$var=$value"$'\n'
    done
    # The hotspot's network, from IIAB's address on it (IIAB's hotspot is a /24).
    time_lan_ip="$(iiab_env LAN_IP 10.10.10.10)"
    time_settings+="Environment=FAYA_TIME_NETWORK=${time_lan_ip%.*}.0/24"

    # shellcheck disable=SC2154 # $here is install.sh's folder
    if put_file "$time_helper" 755 < "$here/files/time-from-devices.py"; then time_changed=1; fi

    if put_file "$time_unit" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# Set the clock from visitors' devices after a power cut (plans#22).
[Unit]
Description=Faya Spot: set the clock from visitors' devices
After=systemd-timesyncd.service

[Service]
ExecStart=/usr/bin/python3 $time_helper
$time_settings
DynamicUser=yes
AmbientCapabilities=CAP_SYS_TIME
CapabilityBoundingSet=CAP_SYS_TIME
NoNewPrivileges=yes
RuntimeDirectory=faya-time
RuntimeDirectoryPreserve=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
Restart=on-failure
RestartSec=5s

[Install]
WantedBy=multi-user.target
EOF
    then
        time_changed=1
    fi

    if put_file "$time_nginx" 644 <<'EOF'
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# Set the clock from visitors' devices after a power cut (plans#22): the IIAB home page sends the
# visitor's time to /faya-time, which goes to our helper (faya-spot-time.service).
location = /faya-time {
    limit_except POST { deny all; }
    proxy_pass http://127.0.0.1:8919;
    proxy_set_header X-Real-IP $remote_addr;
    client_max_body_size 1k;
    access_log off;
}
location = /home/index.html {
    sub_filter '</body>' '<script>(function(){var t=String(Date.now());try{if(navigator.sendBeacon&&navigator.sendBeacon("/faya-time",t))return}catch(e){}try{var x=new XMLHttpRequest();x.open("POST","/faya-time");x.send(t)}catch(e){}})()</script></body>';
    sub_filter_once on;
}
EOF
    then
        # Check nginx's settings before reloading; show its messages only if they're wrong.
        if [[ -z $FAYA_ROOT ]] && ! nginx_check="$(nginx -t -q 2>&1)"; then
            echo "$nginx_check" >&2
            exit 1
        fi
        reload_service nginx
        time_nginx_changed=1
    fi

    if [[ -n $FAYA_ROOT ]]; then
        if [[ $time_changed -eq 1 ]]; then echo "  (test mode: not starting faya-spot-time)"; elif [[ $time_nginx_changed -eq 0 ]]; then echo "  up to date"; fi
    elif [[ $time_changed -eq 1 ]]; then
        systemctl daemon-reload
        systemctl enable -q faya-spot-time
        systemctl restart faya-spot-time
        echo "  started faya-spot-time"
    elif ! systemctl is-enabled -q faya-spot-time || ! systemctl is-active -q faya-spot-time; then
        systemctl enable -q --now faya-spot-time
        echo "  started faya-spot-time"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
    elif [[ $time_nginx_changed -eq 0 ]]; then
        echo "  up to date"
    fi
else
    if [[ -z $FAYA_ROOT ]] && systemctl is-enabled -q faya-spot-time 2>/dev/null; then
        systemctl disable -q --now faya-spot-time
        echo "  stopped faya-spot-time"
    fi
    time_removed=0
    if remove_file "$time_unit"; then time_removed=1; reload_systemd; fi
    if remove_file "$time_helper"; then time_removed=1; fi
    if remove_file "$time_nginx"; then time_removed=1; reload_service nginx; fi
    if [[ $time_removed -eq 0 ]]; then echo "  turned off"; fi
fi
