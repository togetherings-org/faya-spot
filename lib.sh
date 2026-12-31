# Helpers for install.sh and its steps. Sourced, not run.
# shellcheck shell=bash

FAYA_CHANGED=0

# step_enabled NAME: true unless the settings turn the step off (FAYA_NAME=no).
step_enabled() {
    local var="FAYA_$1"
    [[ ${!var:-yes} != no ]]
}

# iiab_env NAME [DEFAULT]: a value from IIAB's /etc/iiab/iiab.env, read without running it.
iiab_env() {
    local value
    value="$(sed -n "s/^$1=//p" "$FAYA_ROOT/etc/iiab/iiab.env" 2>/dev/null | tail -n 1)"
    echo "${value:-${2:-}}"
}

# library_address: where Calibre-Web is on this box, such as /library: calibreweb_url1, as IIAB last set it up
# (it notes it in iiab.ini). /books, IIAB's own choice, when there's none.
library_address() {
    local value
    value="$(sed -nE 's/^calibreweb_url1[[:space:]]*=[[:space:]]*//p' "$FAYA_ROOT/etc/iiab/iiab.ini" 2>/dev/null | tail -n 1)"
    if [[ $value =~ ^/[A-Za-z0-9_-]+$ ]]; then echo "$value"; else echo /books; fi
}

# put_file PATH MODE < content: write the file only if it's missing or different. MODE - leaves
# the permissions alone, for the boot partition (FAT, which has none).
# True (0) when it changed something.
put_file() {
    local path="$FAYA_ROOT$1" mode="$2" new
    new="$(cat)"
    if [[ -f $path && "$(cat "$path")" == "$new" ]] && [[ $mode == - || "$(stat -c %a "$path")" == "$mode" ]]; then
        return 1
    fi
    mkdir -p "$(dirname "$path")"
    printf '%s\n' "$new" > "$path"
    if [[ $mode != - ]]; then chmod "$mode" "$path"; fi
    echo "  wrote $1"
    FAYA_CHANGED=$((FAYA_CHANGED + 1))
}

# remove_file PATH: remove a file of ours if it's there. True (0) when it removed it.
remove_file() {
    local path="$FAYA_ROOT$1"
    [[ -e $path ]] || return 1
    rm -f "$path"
    echo "  removed $1"
    FAYA_CHANGED=$((FAYA_CHANGED + 1))
}

# restart_service NAME: restart a service; skipped in test mode.
restart_service() {
    if [[ -n $FAYA_ROOT ]]; then
        echo "  (test mode: not restarting $1)"
        return
    fi
    systemctl restart "$1"
    echo "  restarted $1"
}

# reload_service NAME: reload a service's settings without stopping it; skipped in test mode.
reload_service() {
    if [[ -n $FAYA_ROOT ]]; then
        echo "  (test mode: not reloading $1)"
        return
    fi
    systemctl reload "$1"
    echo "  reloaded $1"
}

# reload_systemd: make systemd read changed unit files; skipped in test mode.
reload_systemd() {
    if [[ -n $FAYA_ROOT ]]; then
        echo "  (test mode: not reloading systemd)"
        return
    fi
    systemctl daemon-reload
    echo "  reloaded systemd"
}
