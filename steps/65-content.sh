# The box's content: Kiwix files and Kolibri channels (#18). Sourced by install.sh.
# Switch: FAYA_CONTENT.
#
# Adds what's missing from a list (files/content.list, or /etc/faya-spot/content.list if the box
# has its own): Kiwix files go in IIAB's folder for them, /library/zims/content, checked against
# their SHA-256, and then IIAB's own command adds them to Kiwix. Kolibri channels, whole or only
# some topics, come in with Kolibri's own commands.
#
# It looks on a USB drive first, in a folder named faya-content, and downloads only what isn't
# there: the whole list is over 5 GB. README.md says how to fill a drive. Anything it can't get
# (no internet, say) is named and left for the next run, so the rest of the recipe still runs.
#
# It never deletes content: not when the step is turned off, not when something leaves the list,
# and not an older file when a newer one arrives (it says so instead). It runs before
# 70-edugame-hub.sh, whose Wiki BLAZE needs the Wikipedia for Schools file.
#
# Settings: FAYA_CONTENT_FROM (the folder to look in, if not faya-content on a USB drive).
# shellcheck shell=bash

echo "Content for Kiwix and Kolibri:"
con_zims=/library/zims/content
con_downloads=/library/zims/faya-spot-downloads
con_kolibri_home=/library/kolibri
con_problems=0

con_problem() {
    echo "  $1"
    con_problems=$((con_problems + 1))
}

con_sha256() { sha256sum < "$1" | cut -d' ' -f1; }

# con_zim SIZE SHA256 ADDRESS: put a Kiwix file in place, from the folder or the internet. A file
# that's already there is only checked by its size: reading them all takes minutes on a Pi.
con_zim() {
    local size="$1" sha="$2" url="$3" name part dir older
    name="$(basename "$url")"
    local path="$FAYA_ROOT$con_zims/$name"
    if [[ -f $path && "$(stat -c %s "$path")" == "$size" ]]; then return; fi
    mkdir -p "$FAYA_ROOT$con_zims" "$FAYA_ROOT$con_downloads"
    part="$FAYA_ROOT$con_downloads/$name"

    local have=0
    if [[ -f $part ]]; then have="$(stat -c %s "$part")"; fi
    if (( have > size )); then rm -f "$part"; have=0; fi
    if (( $(df --output=avail -B1 "$FAYA_ROOT$con_downloads" | tail -n 1) < size - have + 1000000000 )); then
        con_problem "not enough room for $name: it needs $((size / 1000000)) MB, and 1 GB left over"
        return
    fi

    local found=""
    for dir in "${con_from[@]}"; do
        if [[ -f $dir/$name && "$(stat -c %s "$dir/$name")" == "$size" ]]; then found="$dir/$name"; break; fi
    done
    if [[ -n $found ]]; then
        echo "  copying $name from $(dirname "$found")"
        cp "$found" "$part" || { rm -f "$part"; con_problem "couldn't copy $name"; return; }
    elif [[ -n $FAYA_ROOT ]]; then
        echo "  (test mode: not downloading $name)"
        return
    elif [[ $have != "$size" ]]; then
        # Carries on from where a download that was cut off had got to, or starts again when the
        # server can't do that (curl's error 33).
        echo "  downloading $name ($((size / 1000000)) MB)"
        local get=(curl -fsSL --connect-timeout 20 --speed-limit 1000 --speed-time 60 --retry 3 -C - -o "$part" "$url") error=0
        "${get[@]}" || error=$?
        if [[ $error -eq 33 ]]; then
            rm -f "$part"
            error=0
            "${get[@]}" || error=$?
        fi
        if [[ $error -ne 0 ]]; then
            con_problem "couldn't download $name; the next run carries on from here. Check the internet, and that the file is still at $url"
            return
        fi
    fi
    if [[ "$(con_sha256 "$part")" != "$sha" ]]; then
        rm -f "$part"
        con_problem "$name doesn't match its checksum, so it was removed"
        return
    fi
    chmod 644 "$part"
    mv "$part" "$path"
    echo "  added $name"
    FAYA_CHANGED=$((FAYA_CHANGED + 1))
    con_zims_added=1
    for older in "$FAYA_ROOT$con_zims/${name%_????-??.zim}"_????-??.zim; do
        if [[ -f $older && $older != "$path" ]]; then
            echo "  $(basename "$older") is still there too: delete it if you don't need both"
        fi
    done
}

# con_missing CHANNEL PARTS: how many of the channel's resources aren't on the box, "none" when
# the channel isn't, and "unknown" when a topic in PARTS isn't in the channel.
con_missing() {
    python3 - "$con_kolibri_home/db.sqlite3" "$1" "$2" <<'PY'
import sqlite3, sys
path, channel, parts = sys.argv[1:]
db = sqlite3.connect("file:%s?mode=ro" % path, uri=True, timeout=30)
if not db.execute("SELECT 1 FROM content_channelmetadata WHERE id = ?", (channel,)).fetchone():
    print("none")
    sys.exit()
missing = set()
for node in [channel] if parts == "all" else parts.split(","):
    # A channel's top topic has the channel's own id in most channels, but not all.
    row = db.execute("SELECT tree_id, lft, rght FROM content_contentnode WHERE channel_id = ? AND "
                     + ("parent_id IS NULL" if parts == "all" else "id = ?"),
                     (channel,) if parts == "all" else (channel, node)).fetchone()
    if not row:
        print("unknown")
        sys.exit()
    missing.update(r[0] for r in db.execute(
        "SELECT id FROM content_contentnode WHERE tree_id = ? AND lft >= ? AND rght <= ? "
        "AND kind != 'topic' AND NOT available", row))
print(len(missing))
PY
}

con_kolibri_run() { runuser -u kolibri -- env KOLIBRI_HOME="$con_kolibri_home" kolibri manage "$@" >/dev/null 2>&1; }

# con_kolibri CHANNEL PARTS NAME: bring in a channel, or some of its topics.
con_kolibri() {
    local channel="$1" parts="$2" name="$3" before after dir
    before="$(con_missing "$channel" "$parts")"
    if [[ $before == 0 ]]; then return; fi
    local only=()
    if [[ $parts != all ]]; then only=(--node_ids "$parts"); fi
    con_kolibri_changed=1

    # From the folder first, then the internet for anything still missing.
    for dir in "${con_from[@]}"; do
        [[ -f $dir/content/databases/$channel.sqlite3 ]] || continue
        echo "  copying $name from $dir"
        if [[ $(con_missing "$channel" "$parts") == none ]]; then con_kolibri_run importchannel disk "$channel" "$dir" || true; fi
        con_kolibri_run importcontent "${only[@]}" disk "$channel" "$dir" || true
    done
    after="$(con_missing "$channel" "$parts")"
    if [[ $after != 0 ]]; then
        echo "  downloading $name"
        if [[ $after == none ]]; then con_kolibri_run importchannel network "$channel" || true; fi
        if [[ "$(con_missing "$channel" "$parts")" =~ ^[0-9]+$ ]]; then
            con_kolibri_run importcontent "${only[@]}" network "$channel" || true
        fi
        after="$(con_missing "$channel" "$parts")"
    fi
    if [[ $after != "$before" ]]; then FAYA_CHANGED=$((FAYA_CHANGED + 1)); fi
    case $after in
        0) echo "  added $name to Kolibri" ;;
        none) con_problem "couldn't get $name for Kolibri: is there internet?" ;;
        unknown) con_problem "$name has no topic $parts in Kolibri: check the list" ;;
        *) con_problem "$after of $name's resources are still missing from Kolibri: run this again with internet" ;;
    esac
}

if step_enabled CONTENT; then
    # shellcheck disable=SC2154  # here is set by install.sh
    con_list="$here/files/content.list"
    if [[ -f $FAYA_ROOT/etc/faya-spot/content.list ]]; then con_list="$FAYA_ROOT/etc/faya-spot/content.list"; fi
    con_from=()
    if [[ -n ${FAYA_CONTENT_FROM:-} ]]; then
        if [[ ! -d $FAYA_CONTENT_FROM ]]; then
            echo "FAYA_CONTENT_FROM is '$FAYA_CONTENT_FROM', but there's no such folder." >&2
            exit 1
        fi
        con_from=("$FAYA_CONTENT_FROM")
    else
        for con_dir in "$FAYA_ROOT"/media/*/faya-content; do
            if [[ -d $con_dir ]]; then con_from+=("$con_dir"); fi
        done
    fi

    con_changed_before=$FAYA_CHANGED
    con_zims_added=0
    con_kolibri_changed=0
    con_kolibri_here=0
    if [[ -z $FAYA_ROOT ]] && systemctl cat kolibri.service >/dev/null 2>&1; then con_kolibri_here=1; fi
    # The list is read on its own channel (3), so no command inside the loop can swallow it.
    while read -r con_type con_a con_b con_c <&3; do
        case $con_type in
            '' | '#'*) ;;
            zim)
                if [[ ! $con_a =~ ^[0-9]+$ || ! $con_b =~ ^[0-9a-f]{64}$ || ! $con_c =~ ^https?://[^[:space:]]+/[A-Za-z0-9._-]+\.zim$ ]]; then
                    echo "$con_list: this line isn't \"zim SIZE SHA-256 ADDRESS\": zim $con_a $con_b $con_c" >&2
                    exit 1
                fi
                if [[ -z $FAYA_ROOT ]] && ! command -v iiab-make-kiwix-lib >/dev/null; then
                    echo "  Kiwix isn't installed here: skipped $(basename "$con_c")"
                    continue
                fi
                con_zim "$con_a" "$con_b" "$con_c"
                ;;
            kolibri)
                if [[ ! $con_a =~ ^[0-9a-f]{32}$ || ! $con_b =~ ^(all|[0-9a-f]{32}(,[0-9a-f]{32})*)$ || -z $con_c ]]; then
                    echo "$con_list: this line isn't \"kolibri CHANNEL-ID PARTS NAME\": kolibri $con_a $con_b $con_c" >&2
                    exit 1
                fi
                if [[ $con_kolibri_here -eq 0 ]]; then
                    echo "  Kolibri isn't here: skipped $con_c"
                    continue
                fi
                con_kolibri "$con_a" "$con_b" "$con_c"
                ;;
            *)
                echo "$con_list: each line starts with zim or kolibri, not '$con_type'." >&2
                exit 1
                ;;
        esac
    done 3< "$con_list"
    rmdir "$FAYA_ROOT$con_downloads" 2>/dev/null || true

    if [[ $con_zims_added -eq 1 && -z $FAYA_ROOT ]]; then
        iiab-make-kiwix-lib >/dev/null
        echo "  added to Kiwix"
    fi
    # Kolibri's commands can clear the running Kolibri's cache (see 88-sign-in-with-kolibri.sh).
    if [[ $con_kolibri_changed -eq 1 ]]; then restart_service kolibri; fi
    if [[ $con_problems -gt 0 ]]; then
        echo "  $con_problems thing(s) on the list couldn't be added: see above, and run this again"
    elif [[ $FAYA_CHANGED -eq $con_changed_before ]]; then
        echo "  up to date"
    fi
else
    rm -rf "$FAYA_ROOT$con_downloads"
    echo "  turned off (content already on the box stays)"
fi
