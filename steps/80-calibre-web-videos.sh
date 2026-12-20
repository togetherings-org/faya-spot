# A second Calibre-Web for videos (talking-pages#20). Sourced by install.sh.
# Switch: FAYA_CALIBRE_WEB_VIDEOS.
#
# Calibre-Web serves one library per running copy, so books and videos in one library get mixed
# up. IIAB's Calibre-Web stays at /books with its own library; this runs the same installed
# Calibre-Web a second time, at /videos, with its own library, settings, and users:
# - its folder: /library/calibre-web-videos (the library, with an empty Calibre library copied from
#   IIAB's role the first time) and config/ (its settings database). Turning the step off keeps
#   them, so nothing anyone added is lost.
# - its admin account, "Admin", gets a random password the first time, kept on the box in
#   /etc/faya-spot/calibre-web-videos-admin (readable by root only).
# - our own unit (faya-spot-calibre-web-videos.service), with its own port, its own session cookie
#   name (so signing in to one doesn't sign you out of the other), and its own video-download
#   database and folders.
# - our own nginx file: /videos, and an internal location nginx streams its videos from.
# It needs our Calibre-Web fork (calibreweb_repo_url in local_vars.yml, see README), which can
# stream a second library's videos; with IIAB's own, the step says so and does nothing.
# Settings: FAYA_CALIBRE_WEB_VIDEOS_URL (/videos), FAYA_CALIBRE_WEB_VIDEOS_PORT (8084), and
# FAYA_CALIBRE_WEB_VIDEOS_TITLE, the logo text at the top of its pages ("Calibre Videos"; empty
# leaves it to Admin > Edit UI Configuration > Title). The step sets it again if it differs.
# shellcheck shell=bash

echo "Calibre-Web for videos:"
cwv_url="${FAYA_CALIBRE_WEB_VIDEOS_URL:-/videos}"
cwv_port="${FAYA_CALIBRE_WEB_VIDEOS_PORT:-8084}"
cwv_title="${FAYA_CALIBRE_WEB_VIDEOS_TITLE-Calibre Videos}"
cwv_home=/library/calibre-web-videos
cwv_downloads=/library/downloads/calibre-web-videos
cwv_unit=/etc/systemd/system/faya-spot-calibre-web-videos.service
cwv_nginx=/etc/nginx/conf.d/faya-spot-calibre-web-videos.conf
cwv_password_file=/etc/faya-spot/calibre-web-videos-admin
cwv_src=/usr/local/calibre-web-py3
cwv_python="$cwv_src/.venv/bin/python3"

if step_enabled CALIBRE_WEB_VIDEOS; then
    # Checked here so a typo stops the recipe instead of breaking the web server.
    if [[ ! $cwv_url =~ ^/[a-z0-9][a-z0-9-]*$ ]] || [[ $cwv_url =~ ^/(books|libros|livres|kolibri|kiwix|home)$ ]]; then
        echo "FAYA_CALIBRE_WEB_VIDEOS_URL must be one free part of an address, like /videos, not '$cwv_url'." >&2
        exit 1
    fi
    if [[ ! $cwv_port =~ ^[0-9]+$ ]] || ((cwv_port < 1024 || cwv_port > 65535 || cwv_port == 8083)); then
        echo "FAYA_CALIBRE_WEB_VIDEOS_PORT must be a free port from 1024 to 65535 (not 8083), not '$cwv_port'." >&2
        exit 1
    fi
    cwv_name="${cwv_url#/}"
    cwv_stream="/protected-stream-$cwv_name/"

    if [[ -z $FAYA_ROOT && ! -x $cwv_python ]]; then
        echo "  Calibre-Web isn't here, skipped"
    elif [[ -z $FAYA_ROOT ]] && ! grep -q PROTECTED_STREAM_PATH "$cwv_src/cps/constants.py" 2>/dev/null; then
        echo "  This Calibre-Web can't run twice yet, skipped. Set calibreweb_repo_url to our fork in" >&2
        echo "  /etc/iiab/local_vars.yml (see local_vars.example.yml), then: cd /opt/iiab/iiab &&" >&2
        echo "  sudo ./runrole --reinstall calibre-web" >&2
    else
        cwv_changed=0
        if put_file "$cwv_unit" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# A second Calibre-Web, for videos (talking-pages#20), run from IIAB's installed Calibre-Web.
[Unit]
Description=Faya Spot: Calibre-Web for videos
After=network.target

[Service]
Type=simple
User=root
Environment=CALIBRE_PORT=$cwv_port
Environment=COOKIE_PREFIX=${cwv_name}_
Environment=PROTECTED_STREAM_PATH=$cwv_stream
Environment=CACHE_DIRECTORY=$cwv_home/cache
Environment=XKLB_DB_FILE=$cwv_home/xklb-metadata.db
Environment=XKLB_LOG_FILE=/var/log/xklb-$cwv_name.log
Environment=TMPDIR=$cwv_downloads
Environment=TMP_DOWNLOADS_DIR=$cwv_downloads
ExecStartPre=-/usr/bin/mkdir -p $cwv_downloads
ExecStart=$cwv_python $cwv_src/cps.py -p $cwv_home/config/app.db
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
        then
            cwv_changed=1
        fi

        cwv_nginx_changed=0
        if put_file "$cwv_nginx" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# A second Calibre-Web, for videos (talking-pages#20), set up like IIAB's /books.
location $cwv_url/ {
    proxy_set_header        Host            \$http_host;
    proxy_set_header        X-Forwarded-For \$proxy_add_x_forwarded_for;
    proxy_set_header        X-Scheme        \$scheme;
    proxy_set_header        X-Script-Name   "$cwv_url";
    proxy_pass http://127.0.0.1:$cwv_port;
}

# Calibre-Web hands its videos to nginx to stream from here (PROTECTED_STREAM_PATH).
location $cwv_stream {
    internal;
    alias $cwv_home/;
}
EOF
        then
            cwv_nginx_changed=1
        fi

        if [[ -n $FAYA_ROOT ]]; then
            if [[ $((cwv_changed + cwv_nginx_changed)) -gt 0 ]]; then
                echo "  (test mode: not making its library or starting it)"
            else
                echo "  up to date ($cwv_url, port $cwv_port)"
            fi
        else
            # Its folders, owned like IIAB's (root, with the web server's group).
            for dir in "$cwv_home" "$cwv_home/config"; do
                if [[ ! -d $dir ]]; then
                    install -d -o root -g www-data -m 755 "$dir"
                    echo "  made $dir"
                    FAYA_CHANGED=$((FAYA_CHANGED + 1))
                fi
            done
            if [[ ! -f $cwv_home/metadata.db ]]; then
                cwv_empty=/opt/iiab/iiab/roles/calibre-web/files/metadata.db
                if [[ ! -f $cwv_empty ]]; then
                    echo "  No empty Calibre library to start from ($cwv_empty)." >&2
                    exit 1
                fi
                install -o root -g www-data -m 644 "$cwv_empty" "$cwv_home/metadata.db"
                echo "  made an empty library in $cwv_home"
                FAYA_CHANGED=$((FAYA_CHANGED + 1))
                cwv_changed=1
            fi

            # The settings database, the first time: Calibre-Web makes it while setting the admin
            # password, then it takes IIAB's own defaults for new Calibre-Web settings.
            if [[ ! -f $cwv_home/config/app.db ]]; then
                cwv_password="$(head -c 18 /dev/urandom | base64 | tr -d '/+=')Aa1!"
                mkdir -p "$(dirname "$cwv_password_file")"
                (umask 077 && printf 'Calibre-Web for videos (%s): user Admin, password %s\n' \
                    "$cwv_url" "$cwv_password" > "$cwv_password_file")
                if ! (cd "$cwv_src" && "$cwv_python" cps.py -p "$cwv_home/config/app.db" \
                    -s "admin:$cwv_password" >/dev/null); then
                    echo "  Calibre-Web couldn't make its settings database." >&2
                    exit 1
                fi
                "$cwv_python" - "$cwv_home/config/app.db" /opt/iiab/iiab/roles/calibre-web/files/app.db <<'PY'
import sqlite3, sys
db = sqlite3.connect(sys.argv[1])
db.execute("UPDATE user SET name = 'Admin' WHERE name = 'admin'")
# IIAB's defaults for a new Calibre-Web, from its role's settings database.
names = ["config_uploading", "config_anonbrowse", "config_default_role", "config_default_show",
         "config_upload_formats", "config_default_language", "config_default_locale",
         "config_books_per_page", "config_random_books", "config_title_regex", "config_session",
         "config_ratelimiter", "config_password_policy", "config_password_min_length",
         "config_password_number", "config_password_lower", "config_password_upper",
         "config_password_special"]
try:
    iiab = sqlite3.connect("file:" + sys.argv[2] + "?mode=ro", uri=True)
    columns = [row[1] for row in iiab.execute("PRAGMA table_info(settings)")]
    names = [n for n in names if n in columns]
    values = iiab.execute("SELECT " + ", ".join(names) + " FROM settings").fetchone()
    db.execute("UPDATE settings SET " + ", ".join(n + " = ?" for n in names), values)
    # What Admin and Guest may do and see (IIAB lets visitors read and watch without signing in).
    for name, role, sidebar in iiab.execute("SELECT name, role, sidebar_view FROM user WHERE name IN ('Admin', 'Guest')"):
        db.execute("UPDATE user SET role = ?, sidebar_view = ? WHERE name = ?", (role, sidebar, name))
except sqlite3.Error:
    pass
db.commit()
PY
                chown root:www-data "$cwv_home/config/app.db"
                echo "  made its settings; the admin password is in $cwv_password_file"
                FAYA_CHANGED=$((FAYA_CHANGED + 1))
                cwv_changed=1
            fi

            # The settings this step owns: its library, port, log, and title. Set again if they differ.
            if cwv_fixed="$("$cwv_python" - "$cwv_home/config/app.db" "$cwv_home" "$cwv_port" \
                "/var/log/calibre-web-$cwv_name.log" "$cwv_title" <<'PY'
import sqlite3, sys
db = sqlite3.connect(sys.argv[1])
want = {"config_calibre_dir": sys.argv[2], "config_port": int(sys.argv[3]),
        "config_external_port": int(sys.argv[3]), "config_logfile": sys.argv[4]}
if sys.argv[5]:
    want["config_calibre_web_title"] = sys.argv[5]
have = dict(zip(want, db.execute("SELECT " + ", ".join(want) + " FROM settings").fetchone()))
wrong = [k for k in want if have[k] != want[k]]
if wrong:
    db.execute("UPDATE settings SET " + ", ".join(k + " = ?" for k in wrong), [want[k] for k in wrong])
    db.commit()
    print(" ".join(wrong))
PY
)" && [[ -n $cwv_fixed ]]; then
                echo "  set $cwv_fixed"
                FAYA_CHANGED=$((FAYA_CHANGED + 1))
                cwv_changed=1
            fi

            if [[ $cwv_changed -eq 1 ]]; then
                systemctl daemon-reload
                systemctl enable -q faya-spot-calibre-web-videos
                systemctl restart faya-spot-calibre-web-videos
                echo "  started Calibre-Web for videos at $cwv_url"
            elif ! systemctl is-enabled -q faya-spot-calibre-web-videos \
                || ! systemctl is-active -q faya-spot-calibre-web-videos; then
                systemctl enable -q --now faya-spot-calibre-web-videos
                echo "  started Calibre-Web for videos again"
                FAYA_CHANGED=$((FAYA_CHANGED + 1))
            fi
            if [[ $cwv_nginx_changed -eq 1 ]]; then
                # Check nginx's settings before reloading; show its messages only if they're wrong.
                if ! nginx_check="$(nginx -t -q 2>&1)"; then
                    echo "$nginx_check" >&2
                    exit 1
                fi
                reload_service nginx
            fi
            if [[ $((cwv_changed + cwv_nginx_changed)) -eq 0 ]]; then
                echo "  up to date ($cwv_url, port $cwv_port)"
            fi
        fi
    fi
else
    if [[ -z $FAYA_ROOT ]] && systemctl is-enabled -q faya-spot-calibre-web-videos 2>/dev/null; then
        systemctl disable -q --now faya-spot-calibre-web-videos
        echo "  stopped Calibre-Web for videos (its library stays in $cwv_home)"
    fi
    cwv_removed=0
    if remove_file "$cwv_unit"; then cwv_removed=1; reload_systemd; fi
    if remove_file "$cwv_nginx"; then cwv_removed=1; reload_service nginx; fi
    if [[ $cwv_removed -eq 0 ]]; then echo "  turned off"; fi
fi
