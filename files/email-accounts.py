#!/usr/bin/env python3
"""Faya Spot: who has a mailbox on the box (steps/88-email.sh). Run as root by the step and its timer.

    email-accounts.py SETTINGS.json

SETTINGS: {"domains": [...], "keep_days": 30, "map": path, "mail": folder, "state": path,
"kolibri": Kolibri's database, "dovecot": Dovecot's settings file}.

Everyone with a Kolibri account has a mailbox named after their username. People who only have a
Nextcloud account get one when they first open Mail, which makes their folder. The list goes to
Postfix, so mail to anyone else is refused.

- Account deleted in Kolibri: its mailbox is set aside, and removed after keep_days days.
- Account back (Kolibri's own undo): the same person gets the same mailbox back.
- A new account with an old username: a new, empty mailbox. Never the old one.
- Username changed: the mailbox moves to the new name.

Days are counted one at a time as dates go by, not from the clock, since a Pi without a clock board
can start with a wrong date. If Kolibri's list can't be read, or is empty, nothing changes.
Prints a line for each change.
"""
import datetime
import json
import os
import re
import shutil
import subprocess
import sys

NAME = re.compile(r"[a-z0-9_][a-z0-9._-]{0,63}")
QUERY = """
import json, sqlite3, sys
db = sqlite3.connect("file:%s?mode=ro" % sys.argv[1], uri=True, timeout=20)
print(json.dumps(db.execute("SELECT id, username FROM kolibriauth_facilityuser"
                            " WHERE date_deleted IS NULL ORDER BY date_joined, id").fetchall()))
"""


def usable(name):
    return bool(NAME.fullmatch(name)) and ".." not in name and not name.endswith(".")


def kolibri_people(path):
    """{username: id}, or None when it can't be read. As Kolibri's own user, so no file of its
    database ends up belonging to root."""
    if not os.path.exists(path):
        return None
    out = subprocess.run(["runuser", "-u", "kolibri", "--", "python3", "-c", QUERY, path],
                         capture_output=True, text=True, timeout=60, cwd="/")
    if out.returncode != 0:
        print("couldn't read Kolibri's accounts: %s" % out.stderr.strip()[-200:], file=sys.stderr)
        return None
    people = {}
    for uid, username in json.loads(out.stdout):
        name = username.lower()
        if usable(name):
            people.setdefault(name, uid)
    return people


def write(path, text, mode):
    with open(path + ".new", "w", encoding="utf-8") as f:
        f.write(text)
        f.flush()
        os.fsync(f.fileno())
    os.chmod(path + ".new", mode)
    os.replace(path + ".new", path)


def main():
    with open(sys.argv[1], encoding="utf-8") as f:
        s = json.load(f)
    users, removed_dir = os.path.join(s["mail"], "users"), os.path.join(s["mail"], "removed")
    try:
        with open(s["state"], encoding="utf-8") as f:
            state = json.load(f)
    except FileNotFoundError:
        state = {"people": {}, "removed": [], "day": ""}
    before = json.dumps(state, sort_keys=True)

    def sign_out(name):
        subprocess.run(["doveadm", "-c", s["dovecot"], "kick", name], capture_output=True)

    def set_aside(name, uid):
        folder = os.path.join(users, name)
        if not os.path.isdir(folder):
            state["removed"].append({"name": name, "id": uid, "folder": None, "days": 0})
            return
        n = 1
        while os.path.exists(os.path.join(removed_dir, "%s.%d" % (name, n))):
            n += 1
        sign_out(name)
        os.rename(folder, os.path.join(removed_dir, "%s.%d" % (name, n)))
        state["removed"].append({"name": name, "id": uid, "folder": "%s.%d" % (name, n), "days": 0})
        print("set %s's mailbox aside" % name)

    people = kolibri_people(s["kolibri"])
    if people:
        old = state["people"]
        now_by_id = {uid: name for name, uid in people.items()}
        moves = []
        for name, uid in old.items():
            if people.get(name) == uid:
                continue
            if uid in now_by_id:
                moves.append((name, now_by_id[uid], uid))
            else:
                set_aside(name, uid)
        # Two steps, so two people can swap names.
        for name, new, uid in moves:
            if os.path.isdir(os.path.join(users, name)):
                sign_out(name)
                os.rename(os.path.join(users, name), os.path.join(users, "." + uid))
        for name, new, uid in moves:
            if os.path.isdir(os.path.join(users, "." + uid)):
                if os.path.exists(os.path.join(users, new)):
                    set_aside(new, "")
                os.rename(os.path.join(users, "." + uid), os.path.join(users, new))
                print("moved %s's mailbox to %s" % (name, new))
        for name, uid in people.items():
            if uid in old.values():
                continue
            folder = os.path.join(users, name)
            if os.path.isdir(folder) and any(r["name"] == name and r["id"] != uid for r in state["removed"]):
                # Made since by someone still signed in to Nextcloud with the old account.
                set_aside(name, "")
            for r in [r for r in state["removed"] if r["id"] == uid]:
                if r["folder"] and not os.path.exists(folder):
                    os.rename(os.path.join(removed_dir, r["folder"]), folder)
                    print("gave %s's mailbox back" % name)
                    r["folder"] = None
                if not r["folder"]:
                    state["removed"].remove(r)
        state["people"] = people

    today = datetime.date.today().isoformat()
    if state["day"] != today:
        for r in list(state["removed"]):
            r["days"] += 1
            if r["days"] > s["keep_days"]:
                if r["folder"]:
                    shutil.rmtree(os.path.join(removed_dir, r["folder"]), ignore_errors=True)
                    print("removed %s's old mailbox after %d days" % (r["name"], s["keep_days"]))
                state["removed"].remove(r)
        state["day"] = today

    gone = {r["name"] for r in state["removed"]}
    names = set(state["people"]) | {n for n in os.listdir(users) if usable(n) and n not in gone}
    lines = "".join("%s@%s %s\n" % (n, d, n) for n in sorted(names) for d in s["domains"])
    try:
        with open(s["map"], encoding="utf-8") as f:
            have = f.read()
    except FileNotFoundError:
        have = None
    if json.dumps(state, sort_keys=True) != before:
        write(s["state"], json.dumps(state, indent=1, sort_keys=True), 0o600)
    if have != lines:
        kind = subprocess.run(["postconf", "-h", "default_database_type"], capture_output=True, text=True).stdout.strip()
        write(s["map"], lines, 0o644)
        subprocess.run(["postmap", "%s:%s" % (kind, s["map"])], check=True)
        print("%d people can get email" % len(names))


main()
