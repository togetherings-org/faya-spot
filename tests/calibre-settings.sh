#!/usr/bin/env bash
# Tests steps/76-calibre.sh on a pretend box: a settings database like Calibre-Web's, and stand-ins for Calibre.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
FAYA_ROOT="$(mktemp -d)"
trap 'rm -rf "$FAYA_ROOT"' EXIT
db="$FAYA_ROOT/library/calibre-web/config/app.db"
saved="$FAYA_ROOT/var/lib/faya-spot/calibre-settings.json"
mkdir -p "$(dirname "$db")" "$FAYA_ROOT/usr/bin"

run() { # run [FAYA_CALIBRE=no]: the step, as install.sh runs it. Its words are in $said, and its count in $changed.
    said="$(
        set -euo pipefail
        # shellcheck source=lib.sh
        source "$here/lib.sh"
        # shellcheck disable=SC2034
        FAYA_CALIBRE="${1:-yes}"
        # shellcheck source=steps/76-calibre.sh
        source "$here/steps/76-calibre.sh"
        echo "changed=$FAYA_CHANGED"
    )"
    changed="${said##*changed=}"
}
sql() { python3 -c 'import sqlite3, sys; d = sqlite3.connect(sys.argv[1]); r = d.execute(sys.argv[2]).fetchone(); d.commit(); print(*(r or []), sep="|")' "$db" "$1"; }
settings() { sql "SELECT config_binariesdir, config_converterpath, config_embed_metadata FROM settings"; }
is() { if [[ "$1" != "$2" ]]; then echo "$3: expected '$2', got '$1'" >&2; echo "$said" >&2; exit 1; fi; }
calibre() { printf '#!/bin/sh\n' | tee "$FAYA_ROOT/usr/bin/ebook-convert" > "$FAYA_ROOT/usr/bin/calibredb"; chmod +x "$FAYA_ROOT"/usr/bin/*; }
new_db() {
    rm -f "$db" "$saved"
    sql "CREATE TABLE settings (config_binariesdir, config_converterpath, config_embed_metadata)"
    sql "INSERT INTO settings VALUES ('', '', 1)"
}
ours="/usr/bin|/usr/bin/ebook-convert|0"

run; is "$changed" 0 "no Calibre-Web"
sql "CREATE TABLE settings (config_converterpath)"
run; is "$changed" 0 "settings from before Calibre-Web's first start"
grep -q "run this again" <<< "$said"

new_db
run; is "$changed $(settings)" "0 ||1" "no Calibre"
calibre
run; is "$changed $(settings)" "1 $ours" "Calibre found"
run; is "$changed $(settings)" "0 $ours" "a second run"

sql "UPDATE settings SET config_embed_metadata = 1"
run; is "$changed $(settings)" "0 /usr/bin|/usr/bin/ebook-convert|1" "an admin turned the details on again"
run no; is "$changed $(settings)" "1 ||1" "turned off"
run no; is "$changed $(settings)" "0 ||1" "turned off, a second run"

new_db
sql "UPDATE settings SET config_binariesdir = '/opt/mine', config_converterpath = '/opt/mine/ebook-convert'"
run; is "$changed $(settings)" "1 /opt/mine|/opt/mine/ebook-convert|0" "an admin's own Calibre"
run no; is "$(settings)" "/opt/mine|/opt/mine/ebook-convert|1" "an admin's own Calibre, turned off"

new_db
run
rm "$FAYA_ROOT/usr/bin/ebook-convert" "$FAYA_ROOT/usr/bin/calibredb"
run; is "$changed $(settings)" "1 ||1" "Calibre taken out"
run; is "$changed" 0 "Calibre taken out, a second run"
calibre
run; is "$changed $(settings)" "1 $ours" "Calibre put back"
echo "Calibre's settings: all fine"
