# A Home button on every app's pages (plans#29). Sourced by install.sh. Switch: FAYA_HOME_BUTTON.
#
# Apps have no way back to the home page except the browser's back button. IIAB sends every app
# through one nginx server, and loads our nginx files inside it, so one file of ours tells nginx
# to add our script (files/home-button.js) to the end of every page. The script draws a small
# "Home" tab at the top centre. IIAB's files stay as they are.
# - nginx can only change pages it gets uncompressed. Every app sends them that way except Kiwix,
#   so our file also passes Kiwix's two top pages (its library and its reader) to Kiwix itself,
#   asking for them uncompressed. Kiwix's articles show in a frame inside the reader, so they
#   don't need the button, and IIAB's own Kiwix section still serves them.
# - Apps with strict security rules (Nextcloud) only run scripts carrying the number ("nonce")
#   their rules name for that page; nginx copies it from the rules onto our script.
# shellcheck shell=bash

echo "Home button:"
home_script=/usr/local/share/faya-spot/home-button.js
home_nginx=/etc/nginx/conf.d/faya-spot-home-button.conf
home_nonce=/etc/nginx/sites-enabled/faya-spot-home-button-nonce.conf

if step_enabled HOME_BUTTON; then
    home_changed=0
    # shellcheck disable=SC2154 # $here is install.sh's folder
    if put_file "$home_script" 644 < "$here/files/home-button.js"; then home_changed=1; fi
    # Kiwix's address on this box, from IIAB's Kiwix section (none if Kiwix isn't installed).
    home_kiwix="$(sed -n 's|^[[:space:]]*proxy_pass \(http://127\.0\.0\.1:[0-9]*\);.*|\1|p' \
        "$FAYA_ROOT/etc/nginx/conf.d/kiwix-nginx.conf" 2>/dev/null | head -n 1)"
    home_kiwix_section=""
    if [[ -n $home_kiwix ]]; then
        for page in /kiwix/ /kiwix/viewer; do
            home_kiwix_section+="
# Kiwix's $page, asked for uncompressed so the button can be added (IIAB's section serves the rest).
location = $page {
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_set_header Host      \$http_host;
    proxy_set_header Accept-Encoding \"\";
    proxy_http_version 1.1;
    proxy_set_header Connection \"\";
    proxy_pass $home_kiwix;
}
"
        done
    fi
    # The nonce comes from a map, which belongs outside servers: nginx's main settings read
    # sites-enabled there, while conf.d is read inside IIAB's server.
    if put_file "$home_nonce" 644 <<'EOF'
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# The Home button (plans#29): the nonce in a page's security rules, for our script's tag.
map $sent_http_content_security_policy $faya_spot_nonce {
    default "";
    "~nonce-(?<faya_spot_n>[A-Za-z0-9+/=_-]+)" $faya_spot_n;
}
EOF
    then
        home_changed=1
    fi
    if put_file "$home_nginx" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# The Home button (plans#29): our script at the end of every page in this server.
sub_filter '</body>' '<script src="/faya-spot/home-button.js" nonce="\$faya_spot_nonce" defer></script></body>';
sub_filter_once on;

location = /faya-spot/home-button.js {
    alias $home_script;
    default_type application/javascript;
    expires 1h;
}
$home_kiwix_section
EOF
    then
        home_changed=1
    fi
    if [[ $home_changed -eq 1 ]]; then
        # Check nginx's settings before reloading; show its messages only if they're wrong.
        if [[ -z $FAYA_ROOT ]] && ! nginx_check="$(nginx -t -q 2>&1)"; then
            echo "$nginx_check" >&2
            exit 1
        fi
        reload_service nginx
    else
        echo "  up to date"
    fi
else
    home_removed=0
    if remove_file "$home_nginx"; then home_removed=1; fi
    if remove_file "$home_nonce"; then home_removed=1; fi
    if [[ $home_removed -eq 1 ]]; then reload_service nginx; fi
    if remove_file "$home_script"; then home_removed=1; fi
    if [[ $home_removed -eq 0 ]]; then echo "  turned off"; fi
fi
