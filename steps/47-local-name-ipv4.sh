# faya.local gives out only the box's IPv4 address. Sourced by install.sh.
# Switch: FAYA_LOCAL_NAME_IPV4.
#
# avahi announces the box's .local name on the network, with all of its addresses. On a home or
# school network with IPv6 that's a mix of local and public ones, and a computer may use one for
# the page and another for what the page loads next. Browsers now limit what a page from a public
# address may load from a local one, so the page can load without its apps. The box's services
# listen on IPv4, so that address is the one to give out. 46-ipv6-relay.sh still answers anyone who
# reaches the box by IPv6 another way.
#
# avahi's settings file is Debian's, and it reads only one: ours is a copy of it with two settings
# changed (/etc/faya-spot/avahi-daemon.conf), and a systemd drop-in has avahi use it. The copy is
# made again on each run, so changes to Debian's file carry over.
#
# systemd-resolved answers for the name as well, by LLMNR, Windows' older way of finding names. It
# gives Windows only the IPv6 addresses, often before avahi's answer, so a drop-in turns LLMNR off.
# Windows then finds faya.local through avahi. (The bare name, http://faya/, depended on LLMNR.)
# shellcheck shell=bash

echo "The box's .local name:"
lna_debian=/etc/avahi/avahi-daemon.conf
lna_conf=/etc/faya-spot/avahi-daemon.conf
lna_dropin=/etc/systemd/system/avahi-daemon.service.d/faya-spot-ipv4.conf
lna_resolved=/etc/systemd/resolved.conf.d/faya-spot-no-llmnr.conf
lna_changed=0

if step_enabled LOCAL_NAME_IPV4; then
    if put_file "$lna_resolved" 644 <<'EOF2'
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
[Resolve]
LLMNR=no
EOF2
    then
        lna_changed=1
        restart_service systemd-resolved
    fi
elif remove_file "$lna_resolved"; then
    lna_changed=1
    restart_service systemd-resolved
fi

if step_enabled LOCAL_NAME_IPV4 && [[ -f $FAYA_ROOT$lna_debian ]]; then
    lna_avahi=0
    if put_file "$lna_conf" 644 < <(
        echo "# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit."
        echo "# A copy of $lna_debian that leaves out IPv6 addresses."
        awk '
            /^[ \t]*#?[ \t]*(use-ipv6|publish-aaaa-on-ipv4)[ \t]*=/ { next }
            { print }
            /^\[server\]/ { print "use-ipv6=no" }
            /^\[publish\]/ { print "publish-aaaa-on-ipv4=no" }
        ' "$FAYA_ROOT$lna_debian"
    ); then lna_avahi=1; fi
    if put_file "$lna_dropin" 644 <<EOF2
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
[Service]
ExecStart=
ExecStart=/usr/sbin/avahi-daemon -s -f $lna_conf
EOF2
    then
        lna_avahi=1
        reload_systemd
    fi
    if [[ $lna_avahi -eq 1 ]]; then
        restart_service avahi-daemon
    elif [[ $lna_changed -eq 0 ]]; then
        echo "  up to date"
    fi
elif step_enabled LOCAL_NAME_IPV4; then
    echo "  avahi isn't here, skipped"
else
    if remove_file "$lna_dropin"; then
        lna_changed=1
        reload_systemd
        restart_service avahi-daemon
    fi
    if remove_file "$lna_conf"; then lna_changed=1; fi
    [[ $lna_changed -eq 1 ]] || echo "  turned off"
fi
