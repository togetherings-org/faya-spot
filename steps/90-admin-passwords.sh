# The apps' own admin passwords, and a page that lists them (#17). Sourced by install.sh.
# Switch: FAYA_ADMIN_PASSWORDS.
#
# IIAB gives each app one admin account, with a password it publishes in its own documentation, and
# leaves Gitea's and JupyterHub's admin to whoever comes first. The first time this step sees an app,
# it gives that account a random password of four words (files/admin-passwords.py), unless someone
# already chose another one. After that it never changes it again. The passwords are in
# /etc/faya-spot/admin-passwords.json, which only root can read.
#
# The page is /admin/passwords/, linked from the Admin Console's menu, and asks for the console's own
# sign-in. IIAB's files stay as they are: our web server section adds the link as the page is sent.
# The page also has a password generator, which changes nothing.
# FAYA_ADMIN_PASSWORDS_CHANGED: "show" (the default) also lists apps whose password an admin changed
# since, saying so; "hide" leaves them out.
# The Admin Console's own account (such as pi) isn't changed; the page warns if its password is a published one.
# Turning it off takes the page out. The apps keep their passwords, and so does the file.
# shellcheck shell=bash disable=SC2154 # $here is install.sh's folder

echo "The apps' admin passwords:"
adp_before=$FAYA_CHANGED
adp_dir=/usr/local/share/faya-spot/admin-passwords
adp_unit=/etc/systemd/system/faya-spot-admin-passwords.service
adp_nginx=/etc/nginx/conf.d/faya-spot-admin-passwords.conf
adp_port=8921
adp_changed_too="${FAYA_ADMIN_PASSWORDS_CHANGED:-show}"
if [[ $adp_changed_too != show && $adp_changed_too != hide ]]; then
    echo "FAYA_ADMIN_PASSWORDS_CHANGED must be show or hide, not '$adp_changed_too'." >&2
    exit 1
fi

if step_enabled ADMIN_PASSWORDS; then
    adp_service=0
    if put_file "$adp_dir/admin-passwords.py" 755 < "$here/files/admin-passwords.py"; then adp_service=1; fi
    for file in admin-passwords.php admin-passwords-mediawiki.php passphrase-words.txt; do
        put_file "$adp_dir/$file" 644 < "$here/files/$file" || true
    done
    adp_version="$(cat "$here"/files/admin-passwords.{html,css,js} | sha256sum | cut -c1-12)"
    put_file "$adp_dir/page.css" 644 < "$here/files/admin-passwords.css" || true
    put_file "$adp_dir/page.js" 644 < "$here/files/admin-passwords.js" || true
    put_file "$adp_dir/index.html" 644 < <(sed "s/@VERSION@/$adp_version/g" "$here/files/admin-passwords.html") || true

    if put_file "$adp_unit" 644 <<EOF; then adp_service=1; reload_systemd; fi
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# The Passwords page's helper (steps/90-admin-passwords.sh). Only the web server on this box reaches it.
[Unit]
Description=Faya Spot: the Passwords page
After=network.target

[Service]
Environment=FAYA_ADMIN_PASSWORDS_PORT=$adp_port
Environment=FAYA_ADMIN_PASSWORDS_CHANGED=$adp_changed_too
ExecStart=/usr/bin/python3 $adp_dir/admin-passwords.py serve
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

    # The box toolbar's line, if it's on: a section with a line of its own doesn't take the shared one.
    adp_toolbar="$(grep -m1 "^sub_filter '</body>'" "$FAYA_ROOT/etc/nginx/conf.d/faya-spot-box-toolbar.conf" 2>/dev/null || true)"
    if put_file "$adp_nginx" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# The Passwords page (#17), and its link in the Admin Console's menu.
location = /admin/passwords {
    return 302 /admin/passwords/;
}
location ^~ /admin/passwords/ {
    alias $adp_dir/;
    index index.html;
    add_header Cache-Control "no-store" always;
    add_header X-Frame-Options "DENY" always;
    add_header X-Content-Type-Options "nosniff" always;
    location ~ \.(py|php)\$ {
        return 404;
    }
}
location = /admin/passwords/words.txt {
    alias $adp_dir/passphrase-words.txt;
}
location = /admin/passwords/list {
    client_max_body_size 1k;
    proxy_set_header Host \$http_host;
    proxy_read_timeout 120s;
    proxy_pass http://127.0.0.1:$adp_port;
}
location = /admin/index.html {
    alias /opt/admin/console/index.html;
    # The console's script turns every link in its menu into a tab, so this one keeps clear of it.
    sub_filter '<li><a href="#Util">Utilities</a></li>' '<li><a href="#Util">Utilities</a></li><li><a href="/admin/passwords/" onclick="event.stopImmediatePropagation()">Passwords</a></li>';
    $adp_toolbar
    sub_filter_once on;
}
EOF
    then
        if [[ -n $FAYA_ROOT ]]; then
            reload_service nginx
        elif nginx -t >/dev/null 2>&1; then
            reload_service nginx
        else
            echo "  nginx doesn't accept the Passwords page's section, so it's taken out again:" >&2
            nginx -t 2>&1 | grep -m2 emerg >&2 || true
            rm -f "$adp_nginx"
            exit 1
        fi
    fi

    if [[ -z $FAYA_ROOT ]]; then
        adp_out="$(python3 "$adp_dir/admin-passwords.py" setup)"
        if [[ -n $adp_out ]]; then
            while read -r line; do echo "  $line"; done <<< "$adp_out"
            if grep -qv "the next run tries again" <<< "$adp_out"; then
                FAYA_CHANGED=$((FAYA_CHANGED + $(grep -cv "the next run tries again" <<< "$adp_out")))
                # Printed for the person setting up the box, but never into a log or another program.
                if [[ -t 1 ]]; then
                    echo "  Write these down, or see them later on the Passwords page in the Admin Console:"
                    python3 "$adp_dir/admin-passwords.py" show
                else
                    echo "  See them on the Passwords page in the Admin Console"
                fi
            fi
        fi
        if ! systemctl is-enabled -q faya-spot-admin-passwords 2>/dev/null; then
            systemctl enable -q faya-spot-admin-passwords
        fi
        if [[ $adp_service -eq 1 ]] || ! systemctl is-active -q faya-spot-admin-passwords; then
            restart_service faya-spot-admin-passwords
        fi
    fi
else
    if [[ -z $FAYA_ROOT ]] && systemctl is-enabled -q faya-spot-admin-passwords 2>/dev/null; then
        systemctl disable -q --now faya-spot-admin-passwords
    fi
    if remove_file "$adp_unit"; then reload_systemd; fi
    if remove_file "$adp_nginx"; then reload_service nginx; fi
    for file in admin-passwords.py admin-passwords.php admin-passwords-mediawiki.php passphrase-words.txt page.css page.js index.html; do
        remove_file "$adp_dir/$file" || true
    done
    if [[ -d $FAYA_ROOT$adp_dir ]]; then rm -rf "$FAYA_ROOT$adp_dir/__pycache__"; rmdir "$FAYA_ROOT$adp_dir" 2>/dev/null || true; fi
fi
if [[ $FAYA_CHANGED -eq $adp_before ]]; then echo "  up to date"; fi
