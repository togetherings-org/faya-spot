# Kolibri's resources from the wired network (plans#35). Sourced by install.sh. Switch: FAYA_KOLIBRI_CONTENT_PORT.
#
# Kolibri shows HTML5 apps, PDFs, exercises and the like from a second address on its own port,
# kept apart from the main app for safety. Unless told otherwise it picks a random free port at
# every start, and IIAB's firewall drops ports it doesn't know on the wired side (the hotspot lets
# everything in). So from a computer on the same wired network, only videos loaded.
#
# This fixes that port at Kolibri's main port plus one (8010 on IIAB), through our own settings
# file beside IIAB's unit, and lets that one port in from the wired side:
# - /etc/systemd/system/kolibri.service.d/faya-spot-content-port.conf: KOLIBRI_ZIP_CONTENT_PORT.
# - A firewall rule at the top of IIAB's IIAB-INPUT chain. IIAB rebuilds that chain whenever its
#   firewall script runs (at setup, and when the Admin Console turns the internet on or off), and
#   then saves the rules to /etc/iptables/rules.v4. Our faya-spot-kolibri-firewall.path watches
#   that file and puts our rule back each time, and faya-spot-kolibri-firewall.service also adds
#   it at every start. IIAB's firewall script itself stays as it is.
# - faya-spot-kolibri-ipv6.socket and .service: Kolibri only listens on IPv4 (it refuses "::"),
#   but faya.local also has IPv6 addresses, and Firefox gives up on the content frame when IPv6 is
#   refused. systemd's own relay takes IPv6 connections on the port and passes them to Kolibri.
#   IIAB has no IPv6 firewall rules, so no rule is needed for it.
# Setting: FAYA_KOLIBRI_CONTENT_PORT_NUMBER (the port, if Kolibri's main port plus one won't do).
# shellcheck shell=bash

echo "Kolibri's resources from the wired network:"
kcp_dropin=/etc/systemd/system/kolibri.service.d/faya-spot-content-port.conf
kcp_script=/usr/local/lib/faya-spot/kolibri-content-firewall.sh
kcp_service=/etc/systemd/system/faya-spot-kolibri-firewall.service
kcp_path=/etc/systemd/system/faya-spot-kolibri-firewall.path
kcp_relay_socket=/etc/systemd/system/faya-spot-kolibri-ipv6.socket
kcp_relay_service=/etc/systemd/system/faya-spot-kolibri-ipv6.service

# kcp_iiab_var NAME: a value from IIAB's settings, local_vars.yml first, then IIAB's defaults.
kcp_iiab_var() {
    local file value
    for file in "$FAYA_ROOT/etc/iiab/local_vars.yml" "$FAYA_ROOT/opt/iiab/iiab/vars/default_vars.yml"; do
        value="$(sed -n "s/^$1: *\([^ #]*\).*/\1/p" "$file" 2>/dev/null | tail -n 1)"
        if [[ -n $value ]]; then echo "$value"; return; fi
    done
}

if [[ -z $FAYA_ROOT ]] && ! systemctl cat kolibri.service >/dev/null 2>&1; then
    echo "  Kolibri isn't installed here: skipped"
elif step_enabled KOLIBRI_CONTENT_PORT; then
    kcp_main="$(kcp_iiab_var kolibri_http_port)"
    kcp_port="${FAYA_KOLIBRI_CONTENT_PORT_NUMBER:-$(( ${kcp_main:-8009} + 1 ))}"
    if [[ ! $kcp_port =~ ^[0-9]+$ ]] || (( kcp_port < 1024 || kcp_port > 65535 )); then
        echo "FAYA_KOLIBRI_CONTENT_PORT_NUMBER must be a port from 1024 to 65535, not '$kcp_port'." >&2
        exit 1
    fi
    kcp_wan="$(iiab_env IIAB_WAN_DEVICE none)"
    kcp_kolibri_changed=0
    kcp_firewall_changed=0

    if put_file "$kcp_dropin" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# A fixed port for Kolibri's resources (HTML5 apps, PDFs, exercises), so the firewall can let
# them in from the wired network. Kolibri's main port plus one.
[Service]
Environment=KOLIBRI_ZIP_CONTENT_PORT=$kcp_port
EOF
    then
        kcp_kolibri_changed=1
    fi

    if put_file "$kcp_script" 755 <<'EOF'
#!/bin/sh
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# kolibri-content-firewall.sh add|remove|check INTERFACE PORT: our rule letting Kolibri's resources in
# from the wired network, at the top of IIAB's IIAB-INPUT chain. Safe to run again.
set -eu
action=$1 iface=$2 port=$3
rule="-i $iface -p tcp --dport $port -m conntrack --ctstate NEW -m comment --comment faya-spot-kolibri-content -j ACCEPT"
iptables -w 5 -S IIAB-INPUT >/dev/null 2>&1 || exit 0
# shellcheck disable=SC2086 # the rule is split into words on purpose
case $action in
    add) iptables -w 5 -C IIAB-INPUT $rule 2>/dev/null || iptables -w 5 -I IIAB-INPUT 1 $rule ;;
    remove) while iptables -w 5 -C IIAB-INPUT $rule 2>/dev/null; do iptables -w 5 -D IIAB-INPUT $rule; done ;;
    check) iptables -w 5 -C IIAB-INPUT $rule 2>/dev/null ;;
esac
EOF
    then
        kcp_firewall_changed=1
    fi

    if [[ $kcp_wan == none ]]; then
        if remove_file "$kcp_service"; then kcp_firewall_changed=1; fi
        if remove_file "$kcp_path"; then kcp_firewall_changed=1; fi
        echo "  no wired network in IIAB's settings: no firewall rule needed"
    else
        if put_file "$kcp_service" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
[Unit]
Description=Faya Spot: let Kolibri's resources in from the wired network
After=netfilter-persistent.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=$kcp_script add $kcp_wan $kcp_port
ExecStop=$kcp_script remove $kcp_wan $kcp_port

[Install]
WantedBy=multi-user.target
EOF
        then
            kcp_firewall_changed=1
        fi
        if put_file "$kcp_path" 644 <<'EOF'
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# IIAB saves its rebuilt firewall here; put our Kolibri rule back each time.
[Unit]
Description=Faya Spot: watch for IIAB rebuilding its firewall

[Path]
PathChanged=/etc/iptables/rules.v4
Unit=faya-spot-kolibri-firewall-again.service

[Install]
WantedBy=multi-user.target
EOF
        then
            kcp_firewall_changed=1
        fi
        if put_file "${kcp_service%.service}-again.service" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
[Unit]
Description=Faya Spot: put Kolibri's firewall rule back after IIAB rebuilds its firewall

[Service]
Type=oneshot
ExecStart=$kcp_script add $kcp_wan $kcp_port
EOF
        then
            kcp_firewall_changed=1
        fi
    fi

    kcp_relay_changed=0
    if put_file "$kcp_relay_socket" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# Kolibri's resources over IPv6, for browsers (Firefox) that try faya.local's IPv6 addresses.
[Unit]
Description=Faya Spot: Kolibri's resources over IPv6

[Socket]
ListenStream=[::]:$kcp_port
BindIPv6Only=ipv6-only

[Install]
WantedBy=sockets.target
EOF
    then
        kcp_relay_changed=1
    fi
    if put_file "$kcp_relay_service" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
[Unit]
Description=Faya Spot: pass Kolibri's resources from IPv6 to Kolibri
Requires=faya-spot-kolibri-ipv6.socket
After=faya-spot-kolibri-ipv6.socket

[Service]
ExecStart=/usr/lib/systemd/systemd-socket-proxyd --exit-idle-time=10min 127.0.0.1:$kcp_port
DynamicUser=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
NoNewPrivileges=yes
EOF
    then
        kcp_relay_changed=1
    fi

    if [[ -n $FAYA_ROOT ]]; then
        if [[ $((kcp_kolibri_changed + kcp_firewall_changed + kcp_relay_changed)) -gt 0 ]]; then
            echo "  (test mode: not changing the firewall or restarting Kolibri)"
        else
            echo "  up to date (port $kcp_port)"
        fi
    else
        if [[ $((kcp_kolibri_changed + kcp_firewall_changed + kcp_relay_changed)) -gt 0 ]]; then
            systemctl daemon-reload
        fi
        if [[ $kcp_relay_changed -eq 1 ]]; then
            systemctl stop faya-spot-kolibri-ipv6.service 2>/dev/null || true
            systemctl enable -q faya-spot-kolibri-ipv6.socket
            systemctl restart faya-spot-kolibri-ipv6.socket
            echo "  IPv6: port $kcp_port passed to Kolibri"
        elif ! systemctl is-enabled -q faya-spot-kolibri-ipv6.socket \
            || ! systemctl is-active -q faya-spot-kolibri-ipv6.socket; then
            systemctl enable -q --now faya-spot-kolibri-ipv6.socket
            echo "  IPv6: started passing port $kcp_port to Kolibri again"
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
            kcp_relay_changed=1
        fi
        if [[ $kcp_wan != none ]]; then
            if [[ $kcp_firewall_changed -eq 1 ]]; then
                # A new port: take out any rule for an old one first.
                { iptables -w 5 -S IIAB-INPUT 2>/dev/null | grep -- "faya-spot-kolibri-content" || true; } \
                    | sed 's/^-A /-D /' | while read -r old; do eval "iptables -w 5 $old"; done
                systemctl enable -q faya-spot-kolibri-firewall.service faya-spot-kolibri-firewall.path
                systemctl restart faya-spot-kolibri-firewall.service faya-spot-kolibri-firewall.path
                echo "  firewall: port $kcp_port open from $kcp_wan"
            elif ! "$kcp_script" check "$kcp_wan" "$kcp_port" \
                || ! systemctl is-enabled -q faya-spot-kolibri-firewall.path \
                || ! systemctl is-active -q faya-spot-kolibri-firewall.path; then
                "$kcp_script" add "$kcp_wan" "$kcp_port"
                systemctl enable -q --now faya-spot-kolibri-firewall.service faya-spot-kolibri-firewall.path
                echo "  firewall: put back port $kcp_port from $kcp_wan"
                FAYA_CHANGED=$((FAYA_CHANGED + 1))
                kcp_firewall_changed=1
            fi
        fi
        # Restart Kolibri when the port is new, or when it isn't on that port yet (an earlier run
        # stopped partway, Kolibri started before the setting was there, or it failed to start).
        if [[ $kcp_kolibri_changed -eq 0 ]] && systemctl is-enabled -q kolibri \
            && ! ss -Hltn4 "sport = :$kcp_port" | grep -q .; then
            echo "  Kolibri isn't on port $kcp_port yet"
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
            kcp_kolibri_changed=1
        fi
        if [[ $kcp_kolibri_changed -eq 1 ]]; then
            restart_service kolibri
        elif [[ $((kcp_firewall_changed + kcp_relay_changed)) -eq 0 ]]; then
            echo "  up to date (port $kcp_port)"
        fi
    fi
else
    kcp_removed=0
    if [[ -z $FAYA_ROOT ]]; then
        for unit in faya-spot-kolibri-ipv6.socket faya-spot-kolibri-ipv6.service \
            faya-spot-kolibri-firewall.path faya-spot-kolibri-firewall.service; do
            if systemctl is-enabled -q "$unit" 2>/dev/null || systemctl is-active -q "$unit"; then
                systemctl disable -q --now "$unit" 2>/dev/null || systemctl stop "$unit"
            fi
        done
    fi
    for file in "$kcp_relay_socket" "$kcp_relay_service" "$kcp_path" "${kcp_service%.service}-again.service" \
        "$kcp_service" "$kcp_script"; do
        if remove_file "$file"; then kcp_removed=1; fi
    done
    if remove_file "$kcp_dropin"; then
        reload_systemd
        restart_service kolibri
        kcp_removed=1
    elif [[ $kcp_removed -eq 1 ]]; then
        reload_systemd
    fi
    if [[ $kcp_removed -eq 0 ]]; then echo "  turned off"; fi
fi
