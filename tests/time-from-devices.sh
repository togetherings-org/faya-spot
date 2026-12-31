#!/usr/bin/env bash
# Checks the helper that sets the clock from visitors' devices (files/time-from-devices.py), in a
# dry run that changes a pretend clock. Run by GitHub's checks; needs python3 and curl.
# It listens on port 8929, beside a real helper on 8919.
set -euo pipefail

helper="$(cd "$(dirname "$0")/.." && pwd)/files/time-from-devices.py"
url=http://127.0.0.1:8929/js-menu/menu-files/services/set-server-time.php
work="$(mktemp -d)"
pid=""
trap '[[ -n $pid ]] && kill "$pid" 2>/dev/null; rm -rf "$work"' EXIT

# start NAME [SETTING=VALUE...]: start a fresh helper with its own state.
start() {
    local name="$1"; shift
    [[ -n $pid ]] && kill "$pid" && wait "$pid" 2>/dev/null || true
    state="$work/$name"
    mkdir -p "$state"
    env FAYA_TIME_DRY_RUN=1 FAYA_TIME_STATE_DIR="$state" FAYA_TIME_SYNCED_FILE="$state/synced" \
        FAYA_TIME_RTC_FILE="$state/rtc" FAYA_TIME_LISTEN=127.0.0.1:8929 "$@" \
        python3 "$helper" > "$state/log" 2>&1 &
    pid=$!
    for _ in $(seq 50); do
        curl -s -o /dev/null -X POST -d x "$url" && return
        sleep 0.1
    done
    cat "$state/log"; exit 1
}

# send IP MINUTES: a device at IP whose clock is MINUTES ahead of the real time, sent the way IIAB's
# home page sends it.
send() {
    local when
    when="$(python3 -c 'import sys, time; print(time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() + int(sys.argv[1]) * 60)))' "$2")"
    send_form "$1" "user_agent=Mozilla%2F5.0+test&user_utc_datetime=${when//:/%3A}&user_timezone=Africa%2FFreetown"
}

# send_form IP BODY: any form body, from IP.
send_form() {
    curl -s -o /dev/null -X POST -H "X-Real-IP: $1" --data-raw "$2" "$url"
}

# expect PHASE MINUTES: the helper's phase, and how far its pretend clock has moved, to the minute.
expect() {
    local got
    # The helper answers the device first, then saves, so give it a moment.
    for _ in $(seq 20); do
        got="$(python3 -c 'import json, sys; s = json.load(open(sys.argv[1])); print(s["phase"], round(s["pretend"] / 60))' "$state/state.json")"
        [[ $got == "$1 $2" ]] && break
        sleep 0.1
    done
    if [[ $got != "$1 $2" ]]; then
        echo "Expected '$1 $2', got '$got'. Log:"; cat "$state/log"; exit 1
    fi
    echo "  ok: $1, moved $2 minutes"
}

echo "Two devices agree: set the clock forward, never from one device or another network."
start set FAYA_TIME_CHECK_DEVICES=3
send 10.10.10.2 600
expect waiting 0
send 192.168.1.5 600
expect waiting 0
send 10.10.10.3 600
expect checking 600

echo "Three other devices agree, more than agree with the clock: correct it, here backwards."
send 10.10.10.4 540
send 10.10.10.5 541
expect checking 600
send 10.10.10.6 540
expect "done" 540
echo "Done after 3 devices agree with the clock (FAYA_TIME_CHECK_DEVICES=3): it stops listening."
send 10.10.10.7 900
send 10.10.10.8 900
send 10.10.10.9 900
expect "done" 540

echo "A correction never goes before the floor (where the box started, plus how long it has run)."
start floor
send 10.10.10.2 60
send 10.10.10.3 60
expect checking 60
send 10.10.10.4 -30
send 10.10.10.5 -30
send 10.10.10.6 -30
expect checking 0

echo "Anything but a real time in IIAB's format is ignored."
start format
send_form 10.10.10.2 "user_utc_datetime=$(date -u +%s)000"
send_form 10.10.10.3 "user_utc_datetime=2026-13-45T10%3A00%3A00Z"
send_form 10.10.10.4 "user_utc_datetime=2026-01-01T10%3A00%3A00Z%3Becho"
send_form 10.10.10.5 "user_utc_datetime=a&user_utc_datetime=b"
send_form 10.10.10.6 "nothing=here"
python3 -c 'import json, sys; assert json.load(open(sys.argv[1]))["devices"] == {}' "$state/state.json" \
    && echo "  ok: none recorded"

echo "The same device twice counts once."
start once
send 10.10.10.2 60
send 10.10.10.2 60
expect waiting 0

echo "Devices too far apart don't agree (FAYA_TIME_AGREE_MINUTES=2)."
start apart
send 10.10.10.2 60
send 10.10.10.3 63
expect waiting 0

echo "A device that says the box is ahead never moves it back the first time."
start ahead
send 10.10.10.2 -60
send 10.10.10.3 -60
expect checking 0

echo "Internet time wins: nothing changes once the clock has come from the internet."
start internet
touch "$state/synced"
send 10.10.10.2 60
send 10.10.10.3 60
expect "done" 0

echo "A clock board holds the time: nothing to do."
mkdir -p "$work/board" && date +%s > "$work/board/rtc"
start board
send 10.10.10.2 60
send 10.10.10.3 60
expect "done" 0

echo "FAYA_TIME_DEVICES_TO_SET=0 only listens."
start listen FAYA_TIME_DEVICES_TO_SET=0
send 10.10.10.2 60
send 10.10.10.3 60
send 10.10.10.4 60
expect waiting 0

echo "FAYA_TIME_DEVICES_TO_CORRECT=0 never corrects."
start nocorrect FAYA_TIME_DEVICES_TO_CORRECT=0 FAYA_TIME_CHECK_MINUTES=0
send 10.10.10.2 60
send 10.10.10.3 60
send 10.10.10.4 0
send 10.10.10.5 0
send 10.10.10.6 0
send 10.10.10.7 0
expect checking 60

echo "FAYA_TIME_CHECK_MINUTES=1: done once a minute has passed (this waits a minute)."
start minute FAYA_TIME_CHECK_MINUTES=1
send 10.10.10.2 60
send 10.10.10.3 60
expect checking 60
sleep 61
send 10.10.10.4 0
send 10.10.10.5 0
send 10.10.10.6 0
expect "done" 60

echo "A restart of the helper carries on where it was."
start restart
send 10.10.10.2 60
send 10.10.10.3 60
# The helper answers a device before it saves, so wait for that: stopped in between, it has nothing to carry on.
for _ in $(seq 50); do grep -q '"phase": "checking"' "$state/state.json" && break; sleep 0.1; done
kill "$pid"; wait "$pid" 2>/dev/null || true; pid=""
env FAYA_TIME_DRY_RUN=1 FAYA_TIME_STATE_DIR="$state" FAYA_TIME_SYNCED_FILE="$state/synced" \
    FAYA_TIME_RTC_FILE="$state/rtc" FAYA_TIME_LISTEN=127.0.0.1:8929 python3 "$helper" >> "$state/log" 2>&1 &
pid=$!
sleep 1
expect checking 60
grep -q "Carrying on" "$state/log" && echo "  ok: carried on"

echo "All good."
