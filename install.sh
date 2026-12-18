#!/usr/bin/env bash
# faya-spot: add our changes to a stock Internet-in-a-Box. Safe to run again at any time,
# and after every IIAB update. See README.md and CLAUDE.md.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Please run: sudo $0" >&2
    exit 1
fi

if [[ ! -f /etc/iiab/install-flags/iiab-complete ]]; then
    echo "IIAB isn't installed here, or its installer hasn't finished. Install IIAB first." >&2
    exit 1
fi

# The steps come here, one per change, each safe to run again.

echo "faya-spot: nothing to do yet."
