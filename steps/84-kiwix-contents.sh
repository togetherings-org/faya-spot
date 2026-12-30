# An article's contents in Kiwix (#63). Sourced by install.sh. Switch: FAYA_KIWIX_CONTENTS.
#
# Wikipedia's files for Kiwix leave out the contents list, for the reader to show, and the Kiwix server's
# reader doesn't have one. nginx adds our script (files/kiwix-contents.js) to that reader page, found by its
# title, so no other page gets it, and the articles stay as they are. If Kiwix changes the title, the
# list is missing until this step is updated, and everything else still works.
# - nginx can only change pages it gets uncompressed. The box toolbar's step (85) already asks Kiwix for
#   the reader page that way, so this one does it only while the toolbar is turned off.
# When Kiwix's server has a list of its own (github.com/kiwix/kiwix-tools/issues/754), use that instead.
# shellcheck shell=bash

echo "Contents in Kiwix:"
contents_script=/usr/local/share/faya-spot/kiwix-contents.js
contents_nginx=/etc/nginx/conf.d/faya-spot-kiwix-contents.conf
# Kiwix's address on this box, from IIAB's Kiwix section (none if Kiwix isn't installed).
contents_kiwix="$(sed -n 's|^[[:space:]]*proxy_pass \(http://127\.0\.0\.1:[0-9]*\);.*|\1|p' \
    "$FAYA_ROOT/etc/nginx/conf.d/kiwix-nginx.conf" 2>/dev/null | head -n 1 || true)"

if step_enabled KIWIX_CONTENTS && [[ -n $contents_kiwix ]]; then
    contents_changed=0
    # shellcheck disable=SC2154 # $here is install.sh's folder
    if put_file "$contents_script" 644 < "$here/files/kiwix-contents.js"; then contents_changed=1; fi
    # Its version in the page's link, so browsers fetch it again whenever it changes.
    contents_version="$(sha256sum "$FAYA_ROOT$contents_script" | cut -c1-12)"
    contents_page=""
    if ! step_enabled BOX_TOOLBAR; then
        contents_page="
# The reader page, asked for uncompressed and always whole, so the script can be added.
location = /kiwix/viewer {
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_set_header Host      \$http_host;
    proxy_set_header Accept-Encoding \"\";
    proxy_set_header If-None-Match \"\";
    proxy_set_header If-Modified-Since \"\";
    proxy_hide_header ETag;
    proxy_http_version 1.1;
    proxy_set_header Connection \"\";
    proxy_pass $contents_kiwix;
}"
    fi
    if put_file "$contents_nginx" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# An article's contents in Kiwix (#63): our script on Kiwix's reader page.
sub_filter '<title>ZIM Viewer</title>' '<title>ZIM Viewer</title><script src="/faya-spot/kiwix-contents.js?v=$contents_version" defer></script>';

location = /faya-spot/kiwix-contents.js {
    alias $contents_script;
    default_type application/javascript;
    expires 1h;
}
$contents_page
EOF
    then
        contents_changed=1
    fi
    if [[ $contents_changed -eq 1 ]]; then contents_reload=1; else echo "  up to date"; contents_reload=0; fi
else
    contents_reload=0
    if remove_file "$contents_nginx"; then contents_reload=1; fi
    if remove_file "$contents_script"; then contents_reload=1; fi
    if [[ $contents_reload -eq 0 ]]; then
        if step_enabled KIWIX_CONTENTS; then echo "  Kiwix isn't here, skipped"; else echo "  turned off"; fi
    fi
fi
if [[ $contents_reload -eq 1 ]]; then
    if ! step_enabled BOX_TOOLBAR && [[ -e $FAYA_ROOT/etc/nginx/conf.d/faya-spot-box-toolbar.conf ]]; then
        # The toolbar was just turned off. Its step runs next: it takes out its own section for the reader
        # page (nginx refuses two), then reloads nginx for both.
        echo "  (nginx reloads after the toolbar's step)"
    else
        # Check nginx's settings before reloading; show its messages only if they're wrong.
        if [[ -z $FAYA_ROOT ]] && ! contents_check="$(nginx -t -q 2>&1)"; then
            echo "$contents_check" >&2
            exit 1
        fi
        reload_service nginx
    fi
fi
