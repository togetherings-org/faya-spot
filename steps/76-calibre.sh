# Calibre in Calibre-Web, on boxes that have Calibre (calibre-web#30). Sourced by install.sh.
# Switch: FAYA_CALIBRE.
#
# Calibre-Web uses Calibre to turn other kinds of ebook into EPUB, and EPUB into Kindle's formats. It looks for Calibre
# only in /opt/calibre, but IIAB installs it in /usr/bin, so this says where it is. It also turns off "Embed Metadata to
# Ebook File on Download/Conversion/e-mail": with that on, Calibre works on every ebook that someone downloads, one at a
# time, and a class that wants the same book has to wait.
#
# Both are in Calibre-Web's own settings (Admin > Edit Basic Configuration), so this works with IIAB's Calibre-Web and
# with ours. A location that an admin chose is left alone, and so is the second setting once an admin turns it on
# again. Turning the step off, or taking Calibre out, puts back what was there before (kept in /var/lib/faya-spot).
# This step doesn't install Calibre: IIAB does (calibre_install in local_vars.yml).
# shellcheck shell=bash

echo "Calibre in Calibre-Web:"
cal_db="$FAYA_ROOT/library/calibre-web/config/app.db"
if [[ ! -f $cal_db ]]; then
    echo "  Calibre-Web isn't here, skipped"
else
    cal_what=on
    if ! step_enabled CALIBRE; then cal_what=off; fi
    cal_status=0
    # shellcheck disable=SC2154  # here is set by install.sh
    python3 "$here/files/calibre-settings.py" "$cal_what" "$cal_db" \
        "$FAYA_ROOT/var/lib/faya-spot/calibre-settings.json" "$FAYA_ROOT" || cal_status=$?
    case $cal_status in
        0)
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
            restart_service calibre-web
            ;;
        10) if [[ $cal_what == on ]]; then echo "  up to date"; else echo "  turned off"; fi ;;
        11) echo "  Calibre isn't installed, skipped" ;;
        12) echo "  Calibre-Web hasn't made its settings yet: run this again after it has started" ;;
        *) exit "$cal_status" ;;
    esac
fi
