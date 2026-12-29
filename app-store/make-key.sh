#!/usr/bin/env bash
# Make the app store's signing key, once ever (docs/app-store.md). Run it yourself, in Git Bash or any Linux or Mac:
#
#     bash app-store/make-key.sh FOLDER
#
# FOLDER is outside this repository, on a USB stick for example. It gets one file, faya-spot-app-store-key.pem, which
# holds the secret key and its certificate. Then this shows the certificate's fingerprint, which isn't secret.
set -euo pipefail

folder="${1:-}"
if [[ -z $folder || ! -d $folder ]]; then
    echo "Usage: bash app-store/make-key.sh FOLDER (a folder that's there already, outside this repository)" >&2
    exit 2
fi
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
folder="$(cd "$folder" && pwd)"
if [[ $folder/ == "$here"/* ]] || git -C "$folder" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "That folder is in a git repository, where the key could be published by mistake. Choose another." >&2
    exit 1
fi
file="$folder/faya-spot-app-store-key.pem"
if [[ -e $file ]]; then
    echo "$file is there already. Phones trust the first key, so this won't make another over it." >&2
    exit 1
fi

umask 077
parts="$(mktemp -d)"
trap 'rm -rf "$parts"' EXIT
# 30 years. F-Droid doesn't look at the dates, but Java's tools do.
printf '[req]\nprompt = no\ndistinguished_name = name\n[name]\nCN = Faya Spot app store\nO = Togetherings\n' > "$parts/settings"
openssl req -x509 -newkey rsa:4096 -sha256 -nodes -days 10950 -config "$parts/settings" \
    -keyout "$parts/key" -out "$parts/certificate" 2>/dev/null
cat "$parts/key" "$parts/certificate" > "$file"
fingerprint="$(openssl x509 -in "$parts/certificate" -noout -fingerprint -sha256 | cut -d= -f2 | tr -d ':\r\n' | tr 'A-F' 'a-f')"
echo "Made the key: $file"
echo "Keep it secret, and keep a second copy somewhere safe."
echo
echo "Its fingerprint, which isn't secret:"
echo "$fingerprint"
