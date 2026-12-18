# The box answers as faya.spot in the address bar (plans#36). Sourced by install.sh.
# Switch: FAYA_WEB_NAME.
#
# IIAB's web server serves the home page and apps under box.lan and a few other names, and
# sends any other name, faya.spot included, to box.lan. This step adds our own site file,
# /etc/nginx/sites-enabled/faya-spot.conf: a copy of IIAB's /etc/nginx/server.conf with only
# the names changed to faya.spot, so every app IIAB adds works under faya.spot too. IIAB's
# file stays as it is; when an IIAB update changes it, running install.sh again copies it again.
# shellcheck shell=bash

echo "Answering as faya.spot in the address bar:"
web_conf=/etc/nginx/sites-enabled/faya-spot.conf
iiab_server_conf="$FAYA_ROOT/etc/nginx/server.conf"

if step_enabled WEB_NAME; then
    if [[ ! -f $iiab_server_conf ]]; then
        echo "  skipped: IIAB's /etc/nginx/server.conf isn't there" >&2
    elif ! grep -qE '^[[:space:]]*server_name[[:space:]]' "$iiab_server_conf"; then
        echo "  skipped: IIAB's /etc/nginx/server.conf has no server_name line" >&2
    elif put_file "$web_conf" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# A copy of IIAB's /etc/nginx/server.conf that answers as faya.spot (plans#36).
$(sed -E \
    -e 's/^([[:space:]]*)server_name[[:space:]].*;/\1server_name faya.spot www.faya.spot;/' \
    -e 's/[[:space:]]+default_server//' \
    "$iiab_server_conf")
EOF
    then
        if [[ -z $FAYA_ROOT ]] && ! nginx -t -q; then
            remove_file "$web_conf" || true
            echo "nginx refused the new site, so it was taken out again." >&2
            exit 1
        fi
        reload_service nginx
    else
        echo "  up to date"
    fi
else
    if remove_file "$web_conf"; then
        reload_service nginx
    else
        echo "  turned off"
    fi
fi
