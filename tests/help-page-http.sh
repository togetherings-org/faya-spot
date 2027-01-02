#!/usr/bin/env bash
# Checks that the public page at faya.spot never makes browsers use HTTPS (docs/help-page.md). A browser can remember
# that, and then it can't open a box, which only has HTTP. Run it on the internet, not on a box's Wi-Fi.
set -euo pipefail

host="${1:-faya.spot}"
ask() { curl -sS -m 20 -o /dev/null -D - "$1" | tr -d '\r'; }

http="$(ask "http://$host/" || true)"
if ! grep -qi '^server: *github' <<< "$http"; then
    echo "$host isn't GitHub's yet (its DNS or custom domain isn't set), so there's nothing to check."
    exit 0
fi
bad=0
if grep -qi '^location: *https:' <<< "$http"; then
    echo "::error::http://$host goes to HTTPS. Turn off \"Enforce HTTPS\" in Settings > Pages now."
    bad=1
fi
# The website's pages, with and without the last slash (docs/website.md), and an address that only a box has.
for page in /site /site/ /site/app /site/app/privacy /site/app/privacy/ /site/plans /collections; do
    if grep -qi '^location: *https:' <<< "$(ask "http://$host$page" || true)"; then
        echo "::error::http://$host$page goes to HTTPS."
        bad=1
    fi
done
# HTTPS may not answer until GitHub has made a certificate, which is fine.
https="$(ask "https://$host/" 2> /dev/null || true)"
if grep -qi '^strict-transport-security:' <<< "$http"$'\n'"$https"; then
    echo "::error::$host tells browsers to always use HTTPS (Strict-Transport-Security). Don't leave it like this."
    bad=1
fi
if [[ $bad == 0 ]]; then echo "$host never forces HTTPS."; fi
exit "$bad"
