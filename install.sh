#!/usr/bin/env bash
# faya-spot: add our changes to a stock Internet-in-a-Box. Safe to run again at any time,
# and after every IIAB update. See README.md and CLAUDE.md.
#
# Test mode: FAYA_ROOT=/some/folder ./install.sh writes every file under that folder instead
# of /, and restarts nothing. GitHub's checks use it.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --reset-home-groups: write the home page's starting groups again, even where they were changed
# since (steps/89-home-page.sh; it keeps a copy of the menu as it was first). For trying them out.
FAYA_RESET_HOME_GROUPS=0
# shellcheck disable=SC2034 # used by steps/89-home-page.sh
for arg in "$@"; do
    case $arg in
        --reset-home-groups) FAYA_RESET_HOME_GROUPS=1 ;;
        *) echo "Usage: $0 [--reset-home-groups]" >&2; exit 2 ;;
    esac
done
FAYA_ROOT="${FAYA_ROOT:-}"
FAYA_ROOT="${FAYA_ROOT%/}"

if [[ -z $FAYA_ROOT && $EUID -ne 0 ]]; then
    echo "Please run: sudo $0" >&2
    exit 1
fi

if [[ ! -f $FAYA_ROOT/etc/iiab/install-flags/iiab-complete ]]; then
    echo "IIAB isn't installed here, or its installer hasn't finished. Install IIAB first." >&2
    exit 1
fi

# shellcheck source=lib.sh
source "$here/lib.sh"

# Each step's switch, for example FAYA_DNS=no to leave a step out. Every step is on unless
# this file turns it off.
settings="$FAYA_ROOT/etc/faya-spot/settings.conf"
if [[ -f $settings ]]; then
    # shellcheck source=/dev/null
    source "$settings"
fi

echo "faya-spot $(cat "$here/VERSION")${FAYA_ROOT:+ (test mode, in $FAYA_ROOT)}"

for step in "$here"/steps/*.sh; do
    # shellcheck source=/dev/null
    source "$step"
done

if [[ $FAYA_CHANGED -eq 0 ]]; then
    echo "Nothing to change: everything is up to date."
else
    echo "Done: $FAYA_CHANGED change(s)."
fi
