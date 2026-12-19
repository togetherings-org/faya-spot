# IPv6 visitors from the wired network. Sourced by install.sh. Switch: FAYA_IPV6_RELAY.
#
# faya.local comes with the Pi's IPv6 addresses as well as its IPv4 one, and Windows sometimes
# answers a lookup with the IPv6 addresses only. IIAB's web server (port 80) and Kolibri (8009,
# and its content port from 45-kolibri-content-port.sh) only listen on IPv4, so the browser then
# has nothing that works and times out. Firefox also gives up on Kolibri's content frame when IPv6
# is refused, even when it has the IPv4 address.
#
# This takes IPv6 connections on those ports with a small relay that comes with systemd
# (systemd-socket-proxyd) and passes them to the same port on 127.0.0.1. One template, our own:
# faya-spot-ipv6@.socket and faya-spot-ipv6@.service, one instance per port. IIAB's files stay as
# they are.
#
# - Only ports IIAB's IPv4 firewall already lets in from the wired side belong here: IIAB has no
#   IPv6 firewall rules, so a relay would open its port to the whole wired network.
# - A port where something else already listens on IPv6 is skipped, and so is port 80 once
#   IIAB's nginx settings listen on IPv6 themselves.
# - Visitors who come in this way show in IIAB's logs as 127.0.0.1.
# Setting: FAYA_IPV6_RELAY_PORTS (the ports, "80 8009" if unset). Kolibri's content port is added
# while 45-kolibri-content-port.sh is on.
# shellcheck shell=bash

echo "IPv6 visitors from the wired network:"
relay_socket=/etc/systemd/system/faya-spot-ipv6@.socket
relay_service=/etc/systemd/system/faya-spot-ipv6@.service

# relay_instances: the ports with an enabled or running relay.
relay_instances() {
    systemctl list-units --all --plain --no-legend 'faya-spot-ipv6@*.socket' 2>/dev/null \
        | sed -n 's/^faya-spot-ipv6@\([0-9]*\)\.socket.*/\1/p'
    systemctl list-unit-files --plain --no-legend 'faya-spot-ipv6@*.socket' 2>/dev/null \
        | sed -n 's/^faya-spot-ipv6@\([0-9]\+\)\.socket.*/\1/p'
}

# relay_stop PORT: stop and turn off one port's relay.
relay_stop() {
    systemctl disable -q --now "faya-spot-ipv6@$1.socket" 2>/dev/null || true
    systemctl stop "faya-spot-ipv6@$1.service" 2>/dev/null || true
}

if step_enabled IPV6_RELAY; then
    relay_ports="${FAYA_IPV6_RELAY_PORTS-80 8009}"
    # kcp_port: Kolibri's content port, set by 45-kolibri-content-port.sh when it's on.
    if [[ -n ${kcp_port:-} ]] && step_enabled KOLIBRI_CONTENT_PORT && [[ " $relay_ports " != *" $kcp_port "* ]]; then
        relay_ports+=" $kcp_port"
    fi
    read -r -a relay_list <<< "$relay_ports"
    relay_ports="${relay_list[*]}"
    for port in $relay_ports; do
        if [[ ! $port =~ ^[0-9]+$ ]] || (( port < 1 || port > 65535 )); then
            echo "FAYA_IPV6_RELAY_PORTS must be port numbers, not '$port'." >&2
            exit 1
        fi
    done
    relay_changed=0
    if put_file "$relay_socket" 644 <<'EOF'
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# IPv6 visitors from the wired network, for a service that only listens on IPv4. One per port.
[Unit]
Description=Faya Spot: IPv6 visitors on port %i

[Socket]
ListenStream=[::]:%i
BindIPv6Only=ipv6-only

[Install]
WantedBy=sockets.target
EOF
    then
        relay_changed=1
    fi
    if put_file "$relay_service" 644 <<'EOF'
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
[Unit]
Description=Faya Spot: pass IPv6 visitors on port %i to the service on IPv4
Requires=faya-spot-ipv6@%i.socket
After=faya-spot-ipv6@%i.socket

[Service]
ExecStart=/usr/lib/systemd/systemd-socket-proxyd --exit-idle-time=10min 127.0.0.1:%i
DynamicUser=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
NoNewPrivileges=yes
EOF
    then
        relay_changed=1
    fi

    if [[ -n $FAYA_ROOT ]]; then
        if [[ $relay_changed -eq 1 ]]; then
            echo "  (test mode: not starting the relays for ports $relay_ports)"
        else
            echo "  up to date (ports $relay_ports)"
        fi
    else
        if [[ $relay_changed -eq 1 ]]; then systemctl daemon-reload; fi
        relay_said=0
        # Ports no longer wanted.
        for port in $(relay_instances | sort -u); do
            if [[ " $relay_ports " != *" $port "* ]]; then
                relay_stop "$port"
                echo "  stopped the relay for port $port"
                FAYA_CHANGED=$((FAYA_CHANGED + 1))
                relay_said=1
            fi
        done
        for port in $relay_ports; do
            unit="faya-spot-ipv6@$port.socket"
            # IIAB's nginx listening on IPv6 itself one day: leave port 80 to it.
            if [[ $port == 80 ]] && nginx -T 2>/dev/null | grep -qE '^[[:space:]]*listen[[:space:]]+\[::\]:80[;[:space:]]'; then
                if systemctl is-enabled -q "$unit" 2>/dev/null; then
                    relay_stop "$port"
                    echo "  IIAB's web server listens on IPv6 now: stopped the relay for port 80"
                    FAYA_CHANGED=$((FAYA_CHANGED + 1))
                    relay_said=1
                fi
                continue
            fi
            if systemctl is-active -q "$unit"; then
                if [[ $relay_changed -eq 1 ]]; then
                    systemctl stop "faya-spot-ipv6@$port.service" 2>/dev/null || true
                    systemctl restart "$unit"
                fi
                systemctl is-enabled -q "$unit" || systemctl enable -q "$unit"
                continue
            fi
            if ss -Hltn6 "sport = :$port" | grep -q .; then
                echo "  something else listens on IPv6 port $port already: no relay needed"
                relay_said=1
                continue
            fi
            if ! ss -Hltn4 "sport = :$port" | grep -q .; then
                echo "  nothing listens on port $port: no relay for it now"
                relay_said=1
                continue
            fi
            systemctl enable -q --now "$unit"
            echo "  relay for port $port started"
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
            relay_said=1
        done
        if [[ $relay_said -eq 0 ]]; then echo "  up to date (ports $relay_ports)"; fi
    fi
else
    relay_removed=0
    if [[ -z $FAYA_ROOT ]]; then
        for port in $(relay_instances | sort -u); do
            relay_stop "$port"
            echo "  stopped the relay for port $port"
            relay_removed=1
        done
    fi
    if remove_file "$relay_socket"; then relay_removed=1; fi
    if remove_file "$relay_service"; then relay_removed=1; fi
    if [[ $relay_removed -eq 1 ]]; then reload_systemd; else echo "  turned off"; fi
fi
