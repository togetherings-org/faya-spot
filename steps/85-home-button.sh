# A Home button on every app's pages (plans#29). Sourced by install.sh. Switch: FAYA_HOME_BUTTON.
#
# Apps have no way back to the home page except the browser's back button. IIAB sends every app
# through one nginx server, and loads our nginx files inside it, so one file of ours tells nginx
# to add our script (files/home-button.js) to the end of every page. The script draws a small
# "Home" tab at the top centre. nginx can only change pages it gets uncompressed: every app sends
# them that way except Kiwix, which keeps its own home icon. IIAB's files stay as they are.
# shellcheck shell=bash

echo "Home button:"
home_script=/usr/local/share/faya-spot/home-button.js
home_nginx=/etc/nginx/conf.d/faya-spot-home-button.conf

if step_enabled HOME_BUTTON; then
    home_changed=0
    # shellcheck disable=SC2154 # $here is install.sh's folder
    if put_file "$home_script" 644 < "$here/files/home-button.js"; then home_changed=1; fi
    if put_file "$home_nginx" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# The Home button (plans#29): our script at the end of every page in this server.
sub_filter '</body>' '<script src="/faya-spot/home-button.js" defer></script></body>';
sub_filter_once on;

location = /faya-spot/home-button.js {
    alias $home_script;
    default_type application/javascript;
    expires 1h;
}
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
    if remove_file "$home_nginx"; then home_removed=1; reload_service nginx; fi
    if remove_file "$home_script"; then home_removed=1; fi
    if [[ $home_removed -eq 0 ]]; then echo "  turned off"; fi
fi
