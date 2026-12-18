# Keep the system log in memory (plans#22). Sourced by install.sh. Switch: FAYA_LOG_IN_MEMORY.
#
# The system log (journald) was one of the biggest writers to the SD card on an idle box, and
# every write is a chance for a power cut to catch the card in the middle of one. This keeps
# the log in memory, capped at 50 MB, with our own settings file beside the system's
# (/etc/systemd/journald.conf.d/faya-spot.conf). The cost: the log starts empty after every
# restart, including one after a power cut. Logs already on the card stay there, unused.
# shellcheck shell=bash

echo "Keeping the system log in memory:"
journal_conf=/etc/systemd/journald.conf.d/faya-spot.conf

if step_enabled LOG_IN_MEMORY; then
    if put_file "$journal_conf" 644 <<'EOF'
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# Keep the system log in memory, to write less to the SD card (plans#22).
[Journal]
Storage=volatile
RuntimeMaxUse=50M
EOF
    then
        restart_service systemd-journald
    else
        echo "  up to date"
    fi
else
    if remove_file "$journal_conf"; then
        restart_service systemd-journald
    else
        echo "  turned off"
    fi
fi
