# The box toolbar on every app's pages (#13). Sourced by install.sh. Switch: FAYA_BOX_TOOLBAR.
#
# Apps have no way back to the home page except the browser's back button, and each keeps its own
# sign-in. IIAB sends every app through one nginx server, and loads our nginx files inside it, so
# one file of ours tells nginx to add our script (files/box-toolbar.js, with files/home-tiles.js put
# in) to the end of every page. The script draws the toolbar: Apps (the home page, named by
# FAYA_HOME_LINK_NAME, and the home page's groups of apps) and Account (who is
# signed in, and where, and settings for this device). It floats at the top of each app's pages and
# sits in the home page's header. IIAB's files stay as they are.
# - The recipe's earlier name for it was the home button: its old files are taken out.
# - nginx can only change pages it gets uncompressed. Every app sends them that way except Kiwix,
#   so our file also passes Kiwix's two top pages (its library and its reader) to Kiwix itself,
#   asking for them uncompressed. Kiwix's articles show in a frame inside the reader, so they
#   don't need the button, and IIAB's own Kiwix section still serves them.
# - Apps with strict security rules (Nextcloud) only run scripts carrying the number ("nonce")
#   their rules name for that page; nginx copies it from the rules onto our script.
# Apps with a menu of their own also get a link in it, with the same name: Nextcloud, Moodle, and
# Kolibri (below). The name is the box's hostname and "Home" unless it's set ("Faya Home" on
# faya.spot, "Box Home" on box.lan), so it isn't mistaken for the app's own "Home".
# shellcheck shell=bash

echo "Box toolbar:"
home_link_name="${FAYA_HOME_LINK_NAME:-}"
if [[ -z $home_link_name ]]; then
    # The hostname IIAB is set up with (iiab_hostname), each word capitalized: kenema-school
    # gives "Kenema School Home". Plain "Home" if there's none, or it's too long for a menu.
    home_host="$(iiab_env FQDN)"
    home_host="${home_host%%.*}"
    for home_word in ${home_host//[^A-Za-z0-9]/ }; do
        home_link_name+="${home_word^} "
    done
    home_link_name+="Home"
    if [[ ${#home_link_name} -gt 30 ]]; then home_link_name="Home"; fi
fi
if [[ ${#home_link_name} -gt 30 || $home_link_name == *[\|\"\\]* ]]; then
    echo "FAYA_HOME_LINK_NAME must be 30 characters or fewer, without | \" or \\." >&2
    exit 1
fi
# Where the toolbar sits on each app's pages: "app=left:N" or "app=right:N" (N in % or px), the app being
# the first part of its address (nextcloud, books, videos, moodle, kolibri...); the centre otherwise.
home_positions="${FAYA_BOX_TOOLBAR_POSITIONS-bentopdf=right:4% nextcloud=right:10%}"
for home_pos in $home_positions; do
    if ! [[ $home_pos =~ ^[a-z0-9_-]+=(left|right):[0-9]+(\.[0-9]+)?(%|px)$ ]]; then
        echo "FAYA_BOX_TOOLBAR_POSITIONS: \"$home_pos\" isn't like nextcloud=right:20% or moodle=left:120px." >&2
        exit 1
    fi
done
# Whether the toolbar shows the signed-in person's first name (the default) or only its initial, by app,
# with "home" for the home page: "app=name" or "app=initial". Phones always show the initial.
home_names="${FAYA_BOX_TOOLBAR_NAMES-}"
for home_n in $home_names; do
    if ! [[ $home_n =~ ^[a-z0-9_-]+=(name|initial)$ ]]; then
        echo "FAYA_BOX_TOOLBAR_NAMES: \"$home_n\" isn't like nextcloud=initial or home=name." >&2
        exit 1
    fi
done
home_script=/usr/local/share/faya-spot/box-toolbar.js
home_nginx=/etc/nginx/conf.d/faya-spot-box-toolbar.conf
home_nonce=/etc/nginx/sites-enabled/faya-spot-box-toolbar-nonce.conf
# The files of the recipe's earlier name for the toolbar (the home button).
home_old_removed=0
for home_old in /usr/local/share/faya-spot/home-button.js /etc/nginx/conf.d/faya-spot-home-button.conf \
    /etc/nginx/sites-enabled/faya-spot-home-button-nonce.conf; do
    if remove_file "$home_old"; then home_old_removed=1; fi
done

if step_enabled BOX_TOOLBAR; then
    home_changed=$home_old_removed
    # shellcheck disable=SC2154 # $here is install.sh's folder
    # The script, with the settings written in.
    if put_file "$home_script" 644 < <(python3 -c '
import json, sys
text = open(sys.argv[1]).read()
line = "  var LABEL = \"Home\";"
assert line in text
text = text.replace(line, "  var LABEL = " + json.dumps(sys.argv[2]) + ";", 1)
line = "  var POSITIONS = {};"
assert line in text
positions = dict(p.split("=", 1) for p in sys.argv[3].split())
text = text.replace(line, "  var POSITIONS = " + json.dumps(positions, sort_keys=True) + ";", 1)
line = "  var NAMES = {};"
assert line in text
names = dict(p.split("=", 1) for p in sys.argv[4].split())
text = text.replace(line, "  var NAMES = " + json.dumps(names, sort_keys=True) + ";", 1)
line = "  // @include home-tiles.js\n"
assert line in text
sys.stdout.write(text.replace(line, open(sys.argv[5]).read(), 1))
' "$here/files/box-toolbar.js" "$home_link_name" "$home_positions" "$home_names" "$here/files/home-tiles.js"); then home_changed=1; fi
    # Its version in the page's link, so browsers fetch it again whenever it changes.
    home_version="$(sha256sum "$FAYA_ROOT$home_script" | cut -c1-12)"
    # Kiwix's address on this box, from IIAB's Kiwix section (none if Kiwix isn't installed).
    home_kiwix="$(sed -n 's|^[[:space:]]*proxy_pass \(http://127\.0\.0\.1:[0-9]*\);.*|\1|p' \
        "$FAYA_ROOT/etc/nginx/conf.d/kiwix-nginx.conf" 2>/dev/null | head -n 1 || true)"
    home_kiwix_section=""
    if [[ -n $home_kiwix ]]; then
        for page in /kiwix/ /kiwix/viewer; do
            home_kiwix_section+="
# Kiwix's $page, asked for uncompressed so the button can be added (IIAB's section serves the rest).
location = $page {
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_set_header Host      \$http_host;
    proxy_set_header Accept-Encoding \"\";
    # Always the whole page: a browser's copy from before the button would otherwise come back as
    # \"not modified\" and stay without it.
    proxy_set_header If-None-Match \"\";
    proxy_set_header If-Modified-Since \"\";
    proxy_hide_header ETag;
    proxy_http_version 1.1;
    proxy_set_header Connection \"\";
    proxy_pass $home_kiwix;
}
"
        done
    fi
    # Nextcloud compresses its own pages, so nginx can't add the script to them: a section of ours,
    # built from IIAB's Nextcloud section, asks for them uncompressed (none if Nextcloud isn't here).
    home_nextcloud_section="$(python3 "$here/files/nextcloud-pages-nginx.py" "$FAYA_ROOT/etc/nginx/conf.d/nextcloud-nginx.conf")"
    # AWStats opens as two frames, where a page has no place for the toolbar. AWStats has a view without
    # frames, so our section asks for that one unless a link names another (none if AWStats isn't here).
    home_awstats_section=""
    if [[ -e $FAYA_ROOT/etc/nginx/conf.d/awstats-nginx.conf ]]; then
        for page in /awstats /awstats/ /awstats.pl /awstats/awstats.pl; do
            home_awstats_section+="
location = $page {
    if (\$arg_framename ~ \"^(index)?\$\") {
        set \$args framename=none&\$args;
    }
    rewrite ^ /cgi-bin/awstats.pl last;
}
"
        done
    fi
    # The nonce comes from a map, which belongs outside servers: nginx's main settings read
    # sites-enabled there, while conf.d is read inside IIAB's server.
    if put_file "$home_nonce" 644 <<'EOF'
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# The Box toolbar (#13): the nonce in a page's security rules, for our script's tag.
map $sent_http_content_security_policy $faya_spot_nonce {
    default "";
    "~nonce-(?<faya_spot_n>[A-Za-z0-9+/=_-]+)" $faya_spot_n;
}

# Our script is added only to pages (text/html), and nginx calls a file of a type it doesn't know
# a page. Maps' map files (.pmtiles) are one: treated as pages, they lose the byte ranges and
# size the map needs, and the map stays blank. Naming their type keeps them out.
types {
    application/vnd.pmtiles pmtiles;
}
EOF
    then
        home_changed=1
    fi
    if put_file "$home_nginx" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# The Box toolbar (#13): our script at the end of every page in this server.
sub_filter '</body>' '<script src="/faya-spot/box-toolbar.js?v=$home_version" nonce="\$faya_spot_nonce" defer></script></body>';
sub_filter_once on;

location = /faya-spot/box-toolbar.js {
    alias $home_script;
    default_type application/javascript;
    expires 1h;
}
$home_kiwix_section
$home_nextcloud_section
$home_awstats_section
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
    home_removed=$home_old_removed
    if remove_file "$home_nginx"; then home_removed=1; fi
    if remove_file "$home_nonce"; then home_removed=1; fi
    if [[ $home_removed -eq 1 ]]; then reload_service nginx; fi
    if remove_file "$home_script"; then home_removed=1; fi
    if [[ $home_removed -eq 0 ]]; then echo "  turned off"; fi
fi

# Nextcloud also gets the link in its own menu: its official External sites app puts it there
# (once signed in) and at the foot of pages shared by link.
# The step installs the app (from Nextcloud's app store, so it needs the internet the first
# time) and adds its two links beside any sites an admin added; turning the step off takes ours out.
home_occ=/library/www/nextcloud/occ
if [[ -z $FAYA_ROOT && -f $home_occ ]]; then
    home_nc() { (cd "$(dirname "$home_occ")" && sudo -u www-data php occ "$@"); }
    home_sites="$(home_nc config:app:get external sites 2>/dev/null || true)"
    if step_enabled BOX_TOOLBAR; then
        if ! home_nc app:list --enabled 2>/dev/null | grep -q '^  - external:'; then
            if home_nc app:install external >/dev/null 2>&1 || home_nc app:enable external >/dev/null 2>&1; then
                echo "  Nextcloud: added its External sites app"
                FAYA_CHANGED=$((FAYA_CHANGED + 1))
            else
                echo "  Nextcloud: couldn't add its External sites app (it needs the internet the first time), skipped"
            fi
        fi
        home_want=on
    else
        home_want=off
    fi
    # Our links are the ones going to /home/; anyone else's stay as they are.
    if home_new="$(python3 - "$home_want" "$home_sites" "$home_link_name" <<'PY'
import json, sys
want, raw, name = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    sites = json.loads(raw) if raw.strip() else {}
except ValueError:
    sites = {}
if not isinstance(sites, dict):
    sites = {}
ours = {k: v for k, v in sites.items() if isinstance(v, dict) and v.get("url") == "/home/"}
others = {k: v for k, v in sites.items() if k not in ours}
links = []
if want == "on":
    for kind in ("link", "guest"):
        links.append({"name": name, "url": "/home/", "lang": "", "type": kind, "device": "",
                      "icon": "external.svg", "groups": [], "redirect": True})
if sorted(json.dumps(dict(v, id=0), sort_keys=True) for v in ours.values()) == \
   sorted(json.dumps(dict(v, id=0), sort_keys=True) for v in links):
    sys.exit(1)
next_id = max([int(k) for k in others if str(k).isdigit()] + [0]) + 1
for link in links:
    others[str(next_id)] = dict(link, id=next_id)
    next_id += 1
print(json.dumps(others))
PY
)"; then
        if [[ $home_want == off && -z $home_sites ]]; then
            :
        else
            home_nc config:app:set external sites --value="$home_new" >/dev/null
            if [[ $home_want == on ]]; then
                home_nc config:app:set external max_site --value="$(python3 -c 'import json,sys; print(max(map(int, json.loads(sys.argv[1]) or [0])))' "$home_new")" >/dev/null
                echo "  Nextcloud: \"$home_link_name\" in its menu and on shared pages"
            else
                echo "  Nextcloud: took out its home links"
            fi
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
        fi
    fi
fi

# Moodle: its own "custom menu items" setting (Site administration > Appearance > Themes), set with
# Moodle's command-line tool. Our line is the one going to /home/; any others stay as they are.
home_moodle=/opt/iiab/moodle
if [[ -z $FAYA_ROOT && -f $home_moodle/admin/cli/cfg.php ]]; then
    home_mcfg() { sudo -u www-data php "$home_moodle/admin/cli/cfg.php" "$@"; }
    home_items="$(home_mcfg --name=custommenuitems 2>/dev/null || true)"
    home_others="$(printf '%s\n' "$home_items" | grep -v '|/home/[[:space:]]*$' || true)"
    if step_enabled BOX_TOOLBAR; then
        home_wanted="$home_link_name|/home/"
        if [[ -n ${home_others//[[:space:]]/} ]]; then home_wanted="$home_wanted"$'\n'"$home_others"; fi
    else
        home_wanted="$home_others"
    fi
    if [[ "$home_items" != "$home_wanted" ]]; then
        home_mcfg --name=custommenuitems --set="$home_wanted" >/dev/null
        if step_enabled BOX_TOOLBAR; then
            echo "  Moodle: \"$home_link_name\" in its top menu"
        else
            echo "  Moodle: took out its home link"
        fi
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
    fi
fi

# Kolibri: a tiny plugin of ours (files/faya_spot_home) adds the link to its side menu, in Kolibri's
# Python beside the Edugame Hub's plugin. Kolibri reads plugins when it starts, so it restarts when
# the plugin is added, taken out, or renamed.
home_kolibri_home=/library/kolibri
if [[ -z $FAYA_ROOT ]] && systemctl cat kolibri.service >/dev/null 2>&1; then
    home_site="$(python3 -c 'import site; print(site.getsitepackages()[0])')"
    home_plugin="$home_site/faya_spot_home"
    home_kolibri() { runuser -u kolibri -- env KOLIBRI_HOME="$home_kolibri_home" kolibri "$@" >/dev/null 2>&1; }
    home_kchanged=0
    if step_enabled BOX_TOOLBAR; then
        for file in __init__.py kolibri_plugin.py urls.py build/faya_spot_home.side_nav_stats.json \
            static/faya_spot_home.side_nav/side_nav.js; do
            if put_file "$home_plugin/$file" 644 < "$here/files/faya_spot_home/$file"; then home_kchanged=1; fi
        done
        if put_file "$home_plugin/link.json" 644 < <(python3 -c 'import json, sys; print(json.dumps({"label": sys.argv[1], "url": "/home/"}))' "$home_link_name"); then
            home_kchanged=1
        fi
        if ! grep -q '"faya_spot_home"' "$home_kolibri_home/plugins.json" 2>/dev/null \
            || python3 -c 'import json, sys; sys.exit("faya_spot_home" not in json.load(open(sys.argv[1])).get("DISABLED_PLUGINS", []))' "$home_kolibri_home/plugins.json" 2>/dev/null; then
            home_kolibri plugin enable faya_spot_home
            echo "  Kolibri: \"$home_link_name\" in its side menu"
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
            home_kchanged=1
        fi
    elif [[ -d $home_plugin ]]; then
        home_kolibri plugin disable faya_spot_home || true
        rm -rf "$home_plugin"
        echo "  Kolibri: took out its home link"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
        home_kchanged=1
    fi
    if [[ $home_kchanged -eq 1 ]] && systemctl is-enabled -q kolibri; then restart_service kolibri; fi
fi
