# The address bar always shows faya.spot (plans#36). Sourced by install.sh. Switch: FAYA_WEB_NAME.
#
# IIAB's own name for the box is faya.spot (iiab_hostname: faya and iiab_domain: spot in
# local_vars.yml), so IIAB serves everything under faya.spot. IIAB's web server also always
# answers box.lan; this step sends any box.lan address to the same page on faya.spot, with our
# own file in IIAB's location folder (/etc/nginx/conf.d/faya-spot-name.conf). IIAB's files stay
# as they are.
#
# It only does this when IIAB's name is faya.spot: otherwise IIAB would send faya.spot back to
# its own name, and the two would bounce back and forth.
# shellcheck shell=bash

echo "Showing faya.spot in the address bar:"
web_conf=/etc/nginx/conf.d/faya-spot-name.conf
# Faya-spot 0.1.0 drafts used a copy of IIAB's server.conf instead; take it out if it's there.
if remove_file /etc/nginx/sites-enabled/faya-spot.conf; then
    reload_service nginx
fi

fqdn="$(iiab_env FQDN)"
if step_enabled WEB_NAME && [[ $fqdn != faya.spot ]]; then
    echo "  skipped: IIAB's name for the box is '${fqdn:-unknown}', not faya.spot." >&2
    echo "  Set iiab_hostname: faya and iiab_domain: spot in /etc/iiab/local_vars.yml (see README)." >&2
fi

if step_enabled WEB_NAME && [[ $fqdn == faya.spot ]]; then
    if put_file "$web_conf" 644 <<'EOF'
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# Send box.lan addresses to the same page on faya.spot, the box's own name (plans#36).
if ($host ~* ^box(\.lan)?$) {
    return 301 http://faya.spot$request_uri;
}
EOF
    then
        if [[ -z $FAYA_ROOT ]] && ! nginx -t -q; then
            remove_file "$web_conf" || true
            echo "nginx refused the new settings, so they were taken out again." >&2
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
