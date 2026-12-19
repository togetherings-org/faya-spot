#!/usr/bin/env python3
# faya-spot (github.com/togetherings-org/faya-spot): set the clock from visitors' devices (plans#22).
# Installed by steps/60-time-from-devices.sh, which also writes its settings into its systemd unit.
#
# A Pi with no clock board starts after a power cut from the last time it saved, so it's behind by
# however long the power was off. Phones are almost always right, even with no internet. IIAB's
# home page already sends each visitor's time to its set-server-time.php, while its menu setting
# allow_server_time_update is on; our nginx file passes that address to us instead, and once enough
# devices agree, this moves the clock forward to the middle of their times. It keeps
# checking for a while after that, and can correct its own mistake, backwards if need be, but
# never to before the floor: the time the box started from plus how long it has been running.
#
# It does nothing once the clock has come from the internet (internet time always wins), or when a
# clock board holds the time. It runs with only the permission to set the clock. Its state lives in
# /run, so a restart of this helper carries on, and a restart of the box starts it afresh.
#
# Settings (environment), all in minutes or numbers of devices:
#   FAYA_TIME_DEVICES_TO_SET (2)      devices that must agree to set the clock; 0 never sets it
#   FAYA_TIME_DEVICES_TO_CORRECT (3)  devices that must agree to correct it; 0 never corrects it
#   FAYA_TIME_CHECK_DEVICES (10)      stop checking once this many devices agree with the clock; 0: no limit
#   FAYA_TIME_CHECK_MINUTES (60)      stop checking after this many minutes; 0: no limit
#   FAYA_TIME_AGREE_MINUTES (2)       how close devices' times must be to agree; 0: exactly
#   FAYA_TIME_CORRECT_MINUTES (5)     how far off the clock must be to correct it; 0: any difference
# For testing: FAYA_TIME_DRY_RUN=1 changes a pretend clock instead of the real one, and
# FAYA_TIME_STATE_DIR, FAYA_TIME_SYNCED_FILE, and FAYA_TIME_RTC_FILE move the files it uses.

import calendar
import ipaddress
import json
import os
import re
import sys
import time
from urllib.parse import parse_qs
from http.server import BaseHTTPRequestHandler, HTTPServer


def setting(name, default):
    value = os.environ.get(name, "").strip()
    if value == "":
        return float(default)
    try:
        number = float(value)
    except ValueError:
        sys.exit(f"{name} must be a number, not '{value}'.")
    if number < 0:
        sys.exit(f"{name} can't be negative.")
    return number


TO_SET = int(setting("FAYA_TIME_DEVICES_TO_SET", 2))
TO_CORRECT = int(setting("FAYA_TIME_DEVICES_TO_CORRECT", 3))
CHECK_DEVICES = int(setting("FAYA_TIME_CHECK_DEVICES", 10))
CHECK_SECONDS = setting("FAYA_TIME_CHECK_MINUTES", 60) * 60
AGREE_MS = setting("FAYA_TIME_AGREE_MINUTES", 2) * 60_000
CORRECT_MS = setting("FAYA_TIME_CORRECT_MINUTES", 5) * 60_000

LISTEN = os.environ.get("FAYA_TIME_LISTEN", "127.0.0.1:8919")
NETWORK = ipaddress.ip_network(os.environ.get("FAYA_TIME_NETWORK", "10.10.10.0/24"), strict=False)
DRY_RUN = os.environ.get("FAYA_TIME_DRY_RUN", "") == "1"
STATE_DIR = os.environ.get("FAYA_TIME_STATE_DIR") or os.environ.get("RUNTIME_DIRECTORY") or "/run/faya-time"
STATE_FILE = os.path.join(STATE_DIR, "state.json")
SYNCED_FILE = os.environ.get("FAYA_TIME_SYNCED_FILE", "/run/systemd/timesync/synchronized")
RTC_FILE = os.environ.get("FAYA_TIME_RTC_FILE", "/sys/class/rtc/rtc0/since_epoch")

# The time as IIAB's home page sends it: UTC, to the second.
IIAB_TIME = re.compile(r"(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})Z")

# Device times outside these years are mistakes, not clocks worth listening to.
EARLIEST_MS = 1_704_067_200_000  # 2024-01-01
LATEST_MS = 4_102_444_800_000  # 2100-01-01


def log(message):
    print(message, flush=True)


def uptime():
    return time.clock_gettime(time.CLOCK_BOOTTIME)


def minutes(ms):
    return f"{abs(ms) / 60_000:.1f} minutes"


class Helper:
    def __init__(self):
        self.state = self.load()

    def load(self):
        try:
            with open(STATE_FILE) as f:
                state = json.load(f)
            log(f"Carrying on: {state['phase']}, {len(state['devices'])} device(s) so far.")
            return state
        except (OSError, ValueError, KeyError):
            pass
        state = {
            # The real time the box started at, as far as its clock knew: the floor.
            "started": time.time() - uptime(),
            "phase": "waiting",  # then "checking", then "done"
            "check_started": None,
            # device: its time minus how long the box has been running, in milliseconds. Kept that
            # way, not as a difference from the box's clock, so it stays right whoever moves the
            # clock (IIAB's home page can move it too).
            "devices": {},
            "pretend": 0.0,  # dry run only: how far the pretend clock is from the real one
        }
        if self.clock_board_time():
            state["phase"] = "done"
            log("A clock board keeps the time here, so there's nothing to do.")
        else:
            log(
                f"Waiting for {TO_SET} device(s) to agree on the time."
                if TO_SET
                else "FAYA_TIME_DEVICES_TO_SET is 0, so this only listens."
            )
        self.save(state)
        return state

    def save(self, state=None):
        os.makedirs(STATE_DIR, exist_ok=True)
        temp = STATE_FILE + ".new"
        with open(temp, "w") as f:
            json.dump(state or self.state, f)
        os.replace(temp, STATE_FILE)

    @staticmethod
    def clock_board_time():
        try:
            with open(RTC_FILE) as f:
                return int(f.read().strip()) * 1000 >= EARLIEST_MS
        except (OSError, ValueError):
            return False

    def now_ms(self):
        return (time.time() + self.state["pretend"]) * 1000

    def floor_ms(self):
        return (self.state["started"] + uptime()) * 1000

    def move_clock(self, ms):
        if DRY_RUN:
            self.state["pretend"] += ms / 1000
        else:
            time.clock_settime(time.CLOCK_REALTIME, time.time() + ms / 1000)

    def offsets(self):
        """Each device's time minus the box's, in milliseconds."""
        box = self.now_ms() - uptime() * 1000
        return [device - box for device in self.state["devices"].values()]

    def finish(self, why):
        self.state["phase"] = "done"
        log(f"Done until the next start: {why}.")

    @staticmethod
    def device_for(ip):
        # One phone is one device, however many browsers it uses: go by its hardware address.
        try:
            with open("/proc/net/arp") as f:
                for line in f.readlines()[1:]:
                    fields = line.split()
                    if fields[0] == ip and fields[3] != "00:00:00:00:00:00":
                        return fields[3]
        except OSError:
            pass
        return ip

    def biggest_group(self):
        """The most devices whose times are all within AGREE_MS of each other, and their middle time."""
        offsets = sorted(self.offsets())
        best = []
        start = 0
        for end in range(len(offsets)):
            while offsets[end] - offsets[start] > AGREE_MS:
                start += 1
            if end - start + 1 > len(best):
                best = offsets[start:end + 1]
        if not best:
            return 0, 0
        middle = len(best) // 2
        median = best[middle] if len(best) % 2 else (best[middle - 1] + best[middle]) / 2
        return len(best), median

    def report(self, ip, device_ms):
        state = self.state
        if state["phase"] == "done":
            return
        if os.path.exists(SYNCED_FILE):
            self.finish("the clock has come from the internet")
            return
        try:
            if ipaddress.ip_address(ip) not in NETWORK:
                return
        except ValueError:
            return
        if not EARLIEST_MS <= device_ms <= LATEST_MS:
            return
        if state["phase"] == "checking" and CHECK_SECONDS and uptime() - state["check_started"] >= CHECK_SECONDS:
            self.finish(f"checked for {CHECK_SECONDS / 60:g} minutes")
            return

        state["devices"][self.device_for(ip)] = device_ms - uptime() * 1000
        if state["phase"] == "waiting":
            self.try_to_set()
        else:
            self.check()

    def try_to_set(self):
        if not TO_SET:
            return
        count, median = self.biggest_group()
        if count < TO_SET:
            return
        if median > 0:
            self.move_clock(median)
            log(f"Moved the clock forward {minutes(median)}: {count} device(s) agree.")
        else:
            # Never backwards here: the box's own time is the floor.
            log(f"{count} device(s) agree the clock is right, or behind it; left it alone.")
        self.state["phase"] = "checking"
        self.state["check_started"] = uptime()
        self.check()

    def check(self):
        state = self.state
        agreeing = sum(1 for offset in self.offsets() if abs(offset) <= AGREE_MS)
        if TO_CORRECT:
            count, median = self.biggest_group()
            # A correction needs enough devices, more than agree with the clock as it is.
            if count >= TO_CORRECT and count > agreeing and abs(median) > CORRECT_MS:
                change = max(median, self.floor_ms() - self.now_ms())
                if change:
                    self.move_clock(change)
                    direction = "forward" if change > 0 else "back"
                    log(f"Corrected the clock {direction} {minutes(change)}: {count} device(s) agree.")
                agreeing = sum(1 for offset in self.offsets() if abs(offset) <= AGREE_MS)
        if CHECK_DEVICES and agreeing >= CHECK_DEVICES:
            self.finish(f"{agreeing} device(s) agree with the clock")


def device_time_ms(body):
    """The device's time from IIAB's form (user_utc_datetime), in milliseconds, or None."""
    try:
        values = parse_qs(body.decode("ascii"), max_num_fields=8).get("user_utc_datetime", [])
    except (UnicodeDecodeError, ValueError):
        return None
    match = IIAB_TIME.fullmatch(values[0]) if len(values) == 1 else None
    if not match:
        return None
    year, month, day, hour, minute, second = (int(part) for part in match.groups())
    if not (1 <= month <= 12 and 1 <= day <= 31 and hour < 24 and minute < 60 and second < 60):
        return None
    return calendar.timegm((year, month, day, hour, minute, second)) * 1000


class Handler(BaseHTTPRequestHandler):
    timeout = 5
    helper = None

    def do_POST(self):
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length) if 0 < length <= 2048 else b""
        reply = b"Thanks.\n"
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(reply)))
        self.end_headers()
        self.wfile.write(reply)
        device_ms = device_time_ms(body)
        if device_ms is None:
            return
        ip = self.headers.get("X-Real-IP") or self.client_address[0]
        try:
            self.helper.report(ip.strip(), device_ms)
        finally:
            self.helper.save()

    def log_message(self, *args):
        pass


def main():
    host, _, port = LISTEN.rpartition(":")
    Handler.helper = Helper()
    if DRY_RUN:
        log("Dry run: changing a pretend clock, not the real one.")
    HTTPServer((host, int(port)), Handler).serve_forever()


if __name__ == "__main__":
    main()
