# PDF tools: BentoPDF at /bentopdf/ (plans#66). Sourced by install.sh. Switch: FAYA_BENTOPDF.
#
# BentoPDF works in the visitor's own browser, so the box only hands out its files and no PDF is ever
# sent to the box. This step installs a pinned release of our offline build
# (github.com/togetherings-org/bentopdf-offline), checked against the release's SHA256SUMS, in
# /library/www/html/bentopdf, with the nginx settings that come with it. The home page step adds the tile.
#
# - The download (about 205 MB) goes to /var/cache/faya-spot/bentopdf-offline-<version> and is removed
#   once installed. A box without internet can be given the release's two files in that folder first.
#   When it can't be downloaded, the step says so and leaves things as they are, so the rest of the
#   recipe still runs.
# - FAYA_BENTOPDF_FROM installs a build from a file on the box instead, to try one before its release.
#   With no SHA256SUMS beside it, only what's inside is checked. Once the setting is taken out, the next
#   run installs the release in its place, even when both have the same version.
# - The new files are unpacked beside the old ones and take their place in one move, so a run that's cut
#   off never leaves half of them. .faya-spot/installed in the folder says what's there.
# Turning the step off removes all of it. Nobody's PDFs are in it.
#
# Settings: FAYA_BENTOPDF_VERSION (a release, 0.1.0 if unset), and FAYA_BENTOPDF_FROM.
# shellcheck shell=bash disable=SC2154 # $here is install.sh's folder

echo "PDF tools (BentoPDF):"
pdf_version="${FAYA_BENTOPDF_VERSION:-0.1.0}"
pdf_from="${FAYA_BENTOPDF_FROM:-}"
pdf_dir=/library/www/html/bentopdf
pdf_new=/library/www/faya-spot-bentopdf-new
pdf_old=/library/www/faya-spot-bentopdf-old
pdf_nginx=/etc/nginx/conf.d/faya-spot-bentopdf.conf
pdf_cache="/var/cache/faya-spot/bentopdf-offline-$pdf_version"
pdf_release="https://github.com/togetherings-org/bentopdf-offline/releases/download/v$pdf_version"

pdf_sha256() { sha256sum < "$1" | cut -d' ' -f1; }

# pdf_installed: what's in the folder, as "release 0.1.0" or "file <SHA-256>" (empty: nothing of ours).
pdf_installed() { cat "$FAYA_ROOT$pdf_dir/.faya-spot/installed" 2>/dev/null || true; }

# pdf_room MB: whether there's room for this many MB, and 1 GB left over.
pdf_room() {
    mkdir -p "$FAYA_ROOT/library/www"
    if (( $(df --output=avail -B1000000 "$FAYA_ROOT/library/www" | tail -n 1) < $1 + 1000 )); then
        echo "  not enough room: it needs $1 MB, and 1 GB left over"
        return 1
    fi
}

# pdf_matches FILE SUMS: whether the file's checksum is the one SHA256SUMS has for it.
pdf_matches() {
    local expected
    expected="$(awk -v f="$(basename "$1")" '{ sub(/^\*/, "", $2) } $2 == f { print $1 }' "$2")"
    [[ -n $expected && "$(pdf_sha256 "$1")" == "$expected" ]]
}

# pdf_get FILE: a file from the release into the cache, unless it's already there. False if it can't.
pdf_get() {
    local path="$FAYA_ROOT$pdf_cache/$1"
    [[ -f $path ]] && return
    if [[ -n $FAYA_ROOT ]]; then
        echo "  (test mode: not downloading $1)"
        return 1
    fi
    echo "  downloading $1"
    # -C -: carries on from where a download that was cut off had got to.
    if ! curl -fsSL --connect-timeout 20 --speed-limit 1000 --speed-time 60 --retry 3 -C - -o "$path.part" "$pdf_release/$1"; then
        echo "  couldn't download it, skipped. Check the internet, then run this again: it carries on from here."
        return 1
    fi
    mv "$path.part" "$path"
}

# pdf_install ARCHIVE LABEL: unpack a build and put it in place. LABEL is what .faya-spot/installed says.
pdf_install() {
    echo "  unpacking $(basename "$1") (this takes a minute or two)"
    rm -rf "${FAYA_ROOT:?}$pdf_new" "${FAYA_ROOT:?}$pdf_old"
    mkdir -p "$FAYA_ROOT$pdf_new"
    if ! python3 "$here/files/unpack-bentopdf.py" "$1" "$FAYA_ROOT$pdf_new" "$2"; then
        rm -rf "${FAYA_ROOT:?}$pdf_new"
        return 1
    fi
    mkdir -p "$(dirname "$FAYA_ROOT$pdf_dir")"
    if [[ -d $FAYA_ROOT$pdf_dir ]]; then mv "$FAYA_ROOT$pdf_dir" "$FAYA_ROOT$pdf_old" || return 1; fi
    mv "$FAYA_ROOT$pdf_new" "$FAYA_ROOT$pdf_dir" || return 1
    rm -rf "${FAYA_ROOT:?}$pdf_old"
    echo "  installed BentoPDF in $pdf_dir ($2)"
    FAYA_CHANGED=$((FAYA_CHANGED + 1))
}

if step_enabled BENTOPDF; then
    if [[ ! $pdf_version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "FAYA_BENTOPDF_VERSION must be a release number like 0.1.0, not '$pdf_version'." >&2
        exit 1
    fi
    if [[ -n $pdf_from && ! -f $FAYA_ROOT$pdf_from ]]; then
        echo "FAYA_BENTOPDF_FROM is '$pdf_from', but there's no such file." >&2
        exit 1
    fi
    if [[ -e $FAYA_ROOT$pdf_dir && -z "$(pdf_installed)" ]]; then
        echo "$pdf_dir is there, but faya-spot didn't make it. Move it away, or set FAYA_BENTOPDF=no." >&2
        exit 1
    fi
    pdf_changed_before=$FAYA_CHANGED

    if [[ -n $pdf_from ]]; then
        # A build from a file on the box.
        pdf_file="$FAYA_ROOT$pdf_from"
        pdf_sums="$(dirname "$pdf_file")/SHA256SUMS"
        pdf_label="file $(pdf_sha256 "$pdf_file")"
        if [[ "$(pdf_installed)" != "$pdf_label" ]]; then
            if [[ -f $pdf_sums ]]; then
                if ! pdf_matches "$pdf_file" "$pdf_sums"; then
                    echo "$pdf_from doesn't match the SHA256SUMS beside it, so it wasn't installed." >&2
                    exit 1
                fi
            else
                echo "  no SHA256SUMS beside $pdf_from: only checking what's inside"
            fi
            if pdf_room 420; then pdf_install "$pdf_file" "$pdf_label" || exit 1; fi
        fi
    elif [[ "$(pdf_installed)" != "release $pdf_version" ]]; then
        # The release: its checksums, then the build, checked against them.
        pdf_name="bentopdf-offline-box-$pdf_version.tar.xz"
        mkdir -p "$FAYA_ROOT$pdf_cache"
        if pdf_room 630 && pdf_get SHA256SUMS && pdf_get "$pdf_name"; then
            if ! pdf_matches "$FAYA_ROOT$pdf_cache/$pdf_name" "$FAYA_ROOT$pdf_cache/SHA256SUMS"; then
                rm -rf "${FAYA_ROOT:?}$pdf_cache"
                echo "$pdf_name from BentoPDF's release doesn't match its checksum, so it was removed." >&2
                exit 1
            fi
            pdf_install "$FAYA_ROOT$pdf_cache/$pdf_name" "release $pdf_version" || exit 1
            rm -rf "${FAYA_ROOT:?}"/var/cache/faya-spot/bentopdf-offline-*
        fi
        rmdir "$FAYA_ROOT$pdf_cache" 2>/dev/null || true
    fi

    # The nginx settings that came with what's installed.
    if [[ -n "$(pdf_installed)" ]]; then
        if put_file "$pdf_nginx" 644 < <(
            echo "# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit."
            cat "$FAYA_ROOT$pdf_dir/.faya-spot/nginx.conf"
        ); then
            if [[ -z $FAYA_ROOT ]] && ! pdf_check="$(nginx -t -q 2>&1)"; then
                echo "$pdf_check" >&2
                rm -f "$pdf_nginx"
                exit 1
            fi
            reload_service nginx
        fi
        if [[ $FAYA_CHANGED -eq $pdf_changed_before ]]; then echo "  up to date ($(pdf_installed | cut -c1-20))"; fi
    fi
else
    pdf_removed=0
    if remove_file "$pdf_nginx"; then pdf_removed=1; reload_service nginx; fi
    if [[ -n "$(pdf_installed)" ]]; then
        rm -rf "${FAYA_ROOT:?}$pdf_dir"
        echo "  removed $pdf_dir"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
        pdf_removed=1
    fi
    rm -rf "${FAYA_ROOT:?}$pdf_new" "${FAYA_ROOT:?}$pdf_old" "${FAYA_ROOT:?}"/var/cache/faya-spot/bentopdf-offline-*
    if [[ $pdf_removed -eq 0 ]]; then echo "  turned off"; fi
fi
