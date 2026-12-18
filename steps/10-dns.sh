# Reaching the box by name (plans#36). Sourced by install.sh. Switch: FAYA_DNS.
#
# - The box's DNS answers faya.spot with the box's address, as the public record does. Without
#   this, faya.spot reaches the box only while IIAB's captive portal answers every name.
# - Firefox's canary name, use-application-dns.net, gets "no such name", so Firefox turns off its
#   own encrypted DNS and asks the box, and box.lan and faya.spot work in Firefox too.
#
# - box.lan keeps working too, on the box's Wi-Fi only. IIAB used to answer it, until the box's
#   own name became faya.spot (see README); now the web server sends it on to faya.spot.
#
# It's our own file in dnsmasq's folder (/etc/dnsmasq.d/faya-spot.conf); IIAB's files there
# stay as they are.
# shellcheck shell=bash

echo "Reaching the box by name (faya.spot):"
dns_conf=/etc/dnsmasq.d/faya-spot.conf

if step_enabled DNS; then
    lan_ip="$(iiab_env LAN_IP 10.10.10.10)"
    if put_file "$dns_conf" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# The box's own name, the same on every box (plans#36).
address=/faya.spot/$lan_ip
# IIAB's usual name, which older posters and habits use.
address=/box.lan/$lan_ip
# Firefox's canary name: "no such name" keeps Firefox on the box's DNS.
address=/use-application-dns.net/
EOF
    then
        if [[ -z $FAYA_ROOT ]] && ! /usr/share/dnsmasq/systemd-helper checkconfig; then
            remove_file "$dns_conf" || true
            echo "dnsmasq refused the new settings, so they were taken out again." >&2
            exit 1
        fi
        restart_service dnsmasq
    else
        echo "  up to date"
    fi
else
    if remove_file "$dns_conf"; then
        restart_service dnsmasq
    else
        echo "  turned off"
    fi
fi
