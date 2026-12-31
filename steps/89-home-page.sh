# The home page (#13). Sourced by install.sh. Switch: FAYA_HOME_PAGE.
#
# Two parts:
# - Our own home page (files/home-page.*), which nginx serves at /home/ in place of IIAB's page
#   (IIAB's file stays as it is on disk): the box's name and logo (FAYA_HOME_PAGE_NAME and
#   FAYA_HOME_PAGE_LOGO), search across the box, the box toolbar in its header, and the apps in groups
#   that open and close. It reads IIAB's own menu (/library/www/html/home/menu.json), so the Admin
#   Console's menu editor still decides which apps it shows.
# - The starting groups, written into that menu once, the first time (files/home-groups.json, by
#   files/home-groups.py): Learn, Library, Explore, Collaborate, and Administration, as IIAB's own
#   "tabs", with plainer titles for some apps' tiles (Lessons (Kolibri), Books, Files...) and tiles
#   for apps IIAB has none for (Videos, Games, PDF tools, Phone apps, Chat, AWStats, and Munin). Set once, then the admin's:
#   the step keeps a fingerprint of what it wrote (/var/lib/faya-spot/home-page/), and once the
#   menu or a tile is changed since (in the Admin Console, or by IIAB adding an app), it leaves it
#   alone. While it's still ours, Kiwix sites added to the box since are put in Library on the next run.
#   New apps IIAB adds go to its first group, Explore. To write the groups again anyway,
#   run: sudo ./install.sh --reset-home-groups (it keeps a copy of the menu as it was first).
#   CLAUDE.md lists this as a narrow exception to leaving IIAB's files alone: the menu is a file IIAB
#   expects the box's admin to change, and the step only changes it while nobody else has.
# Turning it off puts back IIAB's page, and IIAB's menu and tiles as they were where nobody has
# changed them since.
# files/home-icons/README.md says whose each tile's picture is, and where it comes from.
# This step runs last, so the apps the other steps add have their tiles.
# shellcheck shell=bash disable=SC2154 # $here is install.sh's folder

echo "Home page:"
hp_name="${FAYA_HOME_PAGE_NAME:-Faya Spot}"
if [[ ${#hp_name} -gt 40 ]]; then
    echo "FAYA_HOME_PAGE_NAME must be 40 characters or fewer." >&2
    exit 1
fi
hp_logo_source="${FAYA_HOME_PAGE_LOGO:-}"
if [[ -n $hp_logo_source && ! ( -f $FAYA_ROOT$hp_logo_source && $hp_logo_source =~ \.(svg|png|jpg|jpeg|webp)$ ) ]]; then
    echo "FAYA_HOME_PAGE_LOGO must be a picture file on this box (.svg, .png, .jpg, or .webp): $hp_logo_source" >&2
    exit 1
fi
hp_dir=/usr/local/share/faya-spot/home-page
hp_nginx=/etc/nginx/conf.d/faya-spot-home-page.conf
hp_library="$(library_address)" # for the Books and Videos tiles, and the search
hp_groups() {
    # What's installed, for the tiles of apps IIAB has none for.
    local have="" site
    # Calibre-Web's page for videos, which older ones don't have.
    grep -qF 'data == "videos"' "$FAYA_ROOT/usr/local/calibre-web-py3/cps/web.py" 2>/dev/null && have+=" videos"
    site="$(python3 -c 'import site; print(site.getsitepackages()[0])' 2>/dev/null || true)"
    [[ -d $FAYA_ROOT$site/edugame_hub || -d $FAYA_ROOT/usr/local/lib/python3/dist-packages/edugame_hub ]] && have+=" games"
    [[ -f $FAYA_ROOT/etc/nginx/conf.d/faya-spot-bentopdf.conf ]] && have+=" pdf-tools" # 82-bentopdf.sh
    [[ -f $FAYA_ROOT/etc/nginx/conf.d/faya-spot-app-store.conf ]] && have+=" apps" # 83-app-store.sh
    [[ -d $FAYA_ROOT/library/www/nextcloud/apps/spreed || -d $FAYA_ROOT/library/www/nextcloud/custom_apps/spreed ]] && have+=" chat"
    [[ -f $FAYA_ROOT/var/lib/faya-spot/email/nextcloud-mail-added ]] && have+=" email" # 88-email.sh
    [[ -f $FAYA_ROOT/etc/nginx/conf.d/awstats-nginx.conf ]] && have+=" awstats"
    [[ -f $FAYA_ROOT/etc/nginx/conf.d/munin24-nginx.conf ]] && have+=" munin"
    local status=0
    python3 "$here/files/home-groups.py" "$1" "${FAYA_ROOT:-/}" "$here/files/home-groups.json" "$here/files/home-icons" "$have" "$hp_library" || status=$?
    if [[ $status -eq 0 ]]; then
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
    elif [[ $status -ne 3 ]]; then
        echo "The home page's groups couldn't be written." >&2
        exit 1
    fi
}

if step_enabled HOME_PAGE; then
    hp_changed=0
    # The logo: the admin's picture, or ours.
    if [[ -n $hp_logo_source ]]; then
        hp_logo_ext="${hp_logo_source##*.}"
        hp_logo_file="$FAYA_ROOT$hp_logo_source"
    else
        hp_logo_ext=svg
        hp_logo_file="$here/files/home-icons/faya-spot-logo.svg"
    fi
    for ext in svg png jpg jpeg webp; do
        if [[ $ext != "$hp_logo_ext" ]] && remove_file "$hp_dir/logo.$ext"; then hp_changed=1; fi
    done
    if ! cmp -s "$hp_logo_file" "$FAYA_ROOT$hp_dir/logo.$hp_logo_ext"; then
        mkdir -p "$FAYA_ROOT$hp_dir"
        cp "$hp_logo_file" "$FAYA_ROOT$hp_dir/logo.$hp_logo_ext"
        chmod 644 "$FAYA_ROOT$hp_dir/logo.$hp_logo_ext"
        echo "  wrote $hp_dir/logo.$hp_logo_ext"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
        hp_changed=1
    fi
    if put_file "$hp_dir/home-page.css" 644 < "$here/files/home-page.css"; then hp_changed=1; fi
    if put_file "$hp_dir/home-page.js" 644 < <(python3 -c '
import sys
text = open(sys.argv[1]).read()
line = "  // @include home-tiles.js\n"
assert line in text
library = "calibre(\"/books\", query)"
assert library in text
text = text.replace(library, library.replace("/books", sys.argv[3]))
sys.stdout.write(text.replace(line, open(sys.argv[2]).read(), 1))
' "$here/files/home-page.js" "$here/files/home-tiles.js" "$hp_library"); then hp_changed=1; fi
    # The page, with the name, the logo, and the version of its files (so browsers fetch them again
    # whenever they change).
    hp_version="$(cat "$FAYA_ROOT$hp_dir/home-page.css" "$FAYA_ROOT$hp_dir/home-page.js" | sha256sum | cut -c1-12)"
    hp_logo_version="$(sha256sum "$FAYA_ROOT$hp_dir/logo.$hp_logo_ext" | cut -c1-12)"
    if put_file "$hp_dir/home.html" 644 < <(python3 -c '
import html, sys
text = open(sys.argv[1]).read()
for key, value in (("NAME", html.escape(sys.argv[2])), ("LOGO", sys.argv[3]), ("VERSION", sys.argv[4])):
    assert "{{" + key + "}}" in text
    text = text.replace("{{" + key + "}}", value)
sys.stdout.write(text)
' "$here/files/home-page.html" "$hp_name" "/faya-spot/home-page/logo.$hp_logo_ext?v=$hp_logo_version" "$hp_version"); then hp_changed=1; fi
    # The USB stick's tile shows only while a stick is plugged in: IIAB links each stick in local_content while it's
    # there, and the page asks for the list. Without this address, the page always shows the tile.
    hp_usb="
# The USB sticks plugged in now, for the home page (empty: none).
location = /faya-spot/usb/ {
    alias /library/www/html/local_content/;
    index faya-spot-none;
    autoindex on;
    autoindex_format json;
    add_header Cache-Control no-store;
    access_log off;
}"
    if [[ ${FAYA_HOME_PAGE_USB_ALWAYS:-no} == yes ]]; then hp_usb=""; fi
    if put_file "$hp_nginx" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# The home page (#13): ours at /home/, in place of IIAB's (which stays on disk).
location = /home/ {
    rewrite ^ /faya-spot/home-page/home.html last;
}
location = /home/index.html {
    rewrite ^ /faya-spot/home-page/home.html last;
}
location ^~ /faya-spot/home-page/ {
    alias $hp_dir/;
    expires 1h;
    location = /faya-spot/home-page/home.html {
        alias $hp_dir/home.html;
        default_type text/html;
        expires -1;
    }
}$hp_usb
EOF
    then hp_changed=1; fi
    if [[ $hp_changed -eq 1 ]]; then
        if [[ -z $FAYA_ROOT ]] && ! hp_check="$(nginx -t -q 2>&1)"; then
            echo "$hp_check" >&2
            exit 1
        fi
        reload_service nginx
    fi
    # The first time, IIAB adds the apps and Kiwix sites it has that aren't in its menu yet (its own
    # menu update, which runs only while the menu's autoupdate_menu is on), so they're in a group too.
    if [[ -z $FAYA_ROOT && ! -d /var/lib/faya-spot/home-page && -x /usr/bin/iiab-update-menus ]]; then
        /usr/bin/iiab-update-menus >/dev/null 2>&1 || echo "  IIAB's menu update didn't finish; the groups have what the menu has"
    fi
    if [[ ${FAYA_RESET_HOME_GROUPS:-0} -eq 1 ]]; then hp_groups reset; else hp_groups apply; fi
    [[ $hp_changed -eq 1 ]] || echo "  up to date"
else
    hp_removed=0
    if remove_file "$hp_nginx"; then hp_removed=1; reload_service nginx; fi
    for file in home.html home-page.css home-page.js logo.svg logo.png logo.jpg logo.jpeg logo.webp; do
        if remove_file "$hp_dir/$file"; then hp_removed=1; fi
    done
    rmdir "$FAYA_ROOT$hp_dir" 2>/dev/null || true
    if [[ -d $FAYA_ROOT/var/lib/faya-spot/home-page ]]; then hp_groups remove; hp_removed=1; fi
    [[ $hp_removed -eq 1 ]] || echo "  turned off"
fi
