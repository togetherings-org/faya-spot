# Calibre-Web's title (#13). Sourced by install.sh.
# Switch: FAYA_CALIBRE_WEB_NAME.
#
# Calibre-Web shows its title as the logo text at the top of every page. IIAB's starting settings
# call it "Internet in a Box", like the rest of the box; this says which part it is.
# The title is a setting in Calibre-Web's own settings database (Admin > Edit UI Configuration >
# Title), where the step sets it again if it differs, so change it here rather than there. The
# title it found first is kept in /var/lib/faya-spot, and turning the step off puts it back.
# Setting: FAYA_CALIBRE_WEB_TITLE ("Calibre Library"; empty leaves the title alone).
# shellcheck shell=bash

echo "Calibre-Web's title:"
cwb_db=/library/calibre-web/config/app.db
cwb_python=/usr/local/calibre-web-py3/.venv/bin/python3
cwb_web=/usr/local/calibre-web-py3/cps/web.py
cwb_saved=/var/lib/faya-spot/calibre-web-title
cwb_title="${FAYA_CALIBRE_WEB_TITLE-Calibre Library}"

# cwb_set_title DB TITLE [SAVE_FILE]: set Calibre-Web's title; print "was:" and the old one if it
# changed, and keep the old one in SAVE_FILE the first time.
cwb_set_title() {
    "$cwb_python" - "$@" <<'PY'
import os, sqlite3, sys
db = sqlite3.connect(sys.argv[1])
old = db.execute("SELECT config_calibre_web_title FROM settings").fetchone()[0]
if old != sys.argv[2]:
    if len(sys.argv) > 3 and not os.path.exists(sys.argv[3]):
        os.makedirs(os.path.dirname(sys.argv[3]), exist_ok=True)
        with open(sys.argv[3], "w") as f:
            f.write(old or "")
    db.execute("UPDATE settings SET config_calibre_web_title = ?", (sys.argv[2],))
    db.commit()
    print("was:" + (old or ""))
PY
}

if [[ -n $FAYA_ROOT ]]; then
    echo "  (test mode: no Calibre-Web settings to change)"
elif [[ ! -x $cwb_python || ! -f $cwb_db ]]; then
    echo "  Calibre-Web isn't here, skipped"
elif step_enabled CALIBRE_WEB_NAME; then
    if ! grep -qF 'data == "videos"' "$cwb_web" 2>/dev/null; then
        echo "  this Calibre-Web has no pages for videos and audio yet. To update it: cd /opt/iiab/iiab &&" >&2
        echo "  sudo ./runrole --reinstall calibre-web" >&2
    fi
    if [[ ${#cwb_title} -gt 60 ]]; then
        echo "FAYA_CALIBRE_WEB_TITLE must be 60 characters or fewer." >&2
        exit 1
    fi
    if [[ -n $cwb_title ]] && cwb_old="$(cwb_set_title "$cwb_db" "$cwb_title" "$cwb_saved")" && [[ $cwb_old == was:* ]]; then
        echo "  title: $cwb_title (was ${cwb_old#was:})"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
        restart_service calibre-web
    else
        echo "  up to date"
    fi
else
    if [[ -f $cwb_saved ]]; then
        if cwb_old="$(cwb_set_title "$cwb_db" "$(cat "$cwb_saved")")" && [[ $cwb_old == was:* ]]; then
            echo "  title put back: $(cat "$cwb_saved")"
            restart_service calibre-web
        fi
        rm -f "$cwb_saved"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
    else
        echo "  turned off"
    fi
fi
