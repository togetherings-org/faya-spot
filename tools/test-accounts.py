#!/usr/bin/env python3
"""Test accounts and sample books for a test Faya Spot (#17). Never for a real box: install.sh doesn't run this.

    sudo touch /etc/faya-spot/test-box          say once that this box is only for testing
    sudo tools/test-accounts.py make [FOLDER]   make the accounts, and add the books and videos in FOLDER
    sudo tools/test-accounts.py show            list the accounts and their passwords
    sudo tools/test-accounts.py remove          delete those accounts, their files, and those books

make adds a coach and five learners with made-up names to Kolibri, all in "Class 1", each with a random
password, except one learner with none, for trying how Kolibri asks for a new one (plans#25). They get into the other apps by signing in with Kolibri, as people do on a real box. Books
(.epub and .pdf) go to Calibre Books, and videos (.mp4 and .webm) to Calibre Videos. Running it again adds
only what's missing.

What it made is kept in /etc/faya-spot/test-accounts.json (readable by root only), by each account's own
id, and remove deletes only that: an account someone else made is never touched, even with the same name.
"""
import json
import os
import secrets
import shutil
import sqlite3
import subprocess
import sys
import tempfile

STORE = "/etc/faya-spot/test-accounts.json"
MARK = "/etc/faya-spot/test-box"
WORDS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "files", "passphrase-words.txt")
KOLIBRI_HOME = "/library/kolibri"
CALIBRE = "/usr/local/calibre-web-py3"
NEXTCLOUD = "/library/www/nextcloud"
MAIL = "/library/mail"
CLASS = "Class 1"
PEOPLE = {
    "fatmata_coach": "Fatmata Kamara",
    "ibrahim": "Ibrahim Sesay",
    "mariama": "Mariama Bangura",
    "abu": "Abu Conteh",
    "isatu": "Isatu Koroma",
    "kadiatu": "Kadiatu Turay",
}
COACHES = ("fatmata_coach",)
NO_PASSWORD = ("kadiatu",)
# Each Calibre-Web: its service, its settings database, and the files that belong in it.
LIBRARIES = {
    "books": ("calibre-web", "/library/calibre-web/config/app.db", (".epub", ".pdf")),
    "videos": ("faya-spot-calibre-web-videos", "/library/calibre-web-videos/config/app.db", (".mp4", ".webm")),
}

# Run inside "kolibri shell". Prints one line of JSON after TEST-ACCOUNTS.
KOLIBRI_MAKE = """
import json, os
from kolibri.core.auth.constants.demographics import NOT_SPECIFIED
from kolibri.core.auth.models import Classroom, Facility, FacilityUser
want = json.load(open(os.environ["TEST_ACCOUNTS"]))
out = {"made": {}, "taken": [], "class": None}
facility = Facility.get_default_facility()
room = Classroom.objects.filter(name=want["class"], parent=facility).first()
if room is None:
    room = Classroom.objects.create(name=want["class"], parent=facility)
    out["class"] = room.id
for username, person in want["people"].items():
    if FacilityUser.objects.filter(username__iexact=username, facility=facility).exists():
        out["taken"].append(username)
        continue
    user = FacilityUser(username=username, full_name=person["name"], facility=facility)
    if person["password"]:
        user.set_password(person["password"])
    else:
        user.password = NOT_SPECIFIED  # what Kolibri itself stores for an account with no password
    user.save()
    if person["coach"]:
        facility.add_coach(user)
    else:
        room.add_member(user)
    out["made"][username] = user.id
print("TEST-ACCOUNTS " + json.dumps(out))
"""
KOLIBRI_REMOVE = """
import json, os
from kolibri.core.auth.models import Classroom, FacilityUser
want = json.load(open(os.environ["TEST_ACCOUNTS"]))
people = getattr(FacilityUser, "all_objects", FacilityUser.objects)
for user in people.filter(id__in=want["ids"]):
    user.delete()
room = Classroom.objects.filter(id=want["class"]).first() if want["class"] else None
if room is not None and not room.get_members().exists():
    room.delete()
print("TEST-ACCOUNTS " + json.dumps({"left": people.filter(id__in=want["ids"]).count()}))
"""

# Run with Calibre-Web's own Python, from its folder, so books are added and deleted by its own code.
CALIBRE_RUN = """
import json, os, sys
job = json.load(open(sys.argv[1]))
sys.argv = ["cps.py", "-p", job["db"]]
sys.path.insert(0, os.getcwd())
from cps import create_app, calibre_db, constants, ub
app = create_app()
from flask import g
from cps import editbooks
from cps.db import Books
out = {"added": [], "removed": [], "problems": []}
with app.test_request_context():
    g._login_user = ub.session.query(ub.User).filter(
        ub.User.role.op("&")(constants.ROLE_ADMIN) == constants.ROLE_ADMIN).first()
    g.media_task = True
    for path in job["add"]:
        try:
            book_id = editbooks.move_mediafile(path)[0]
            out["added"].append([os.path.basename(path), calibre_db.get_book(book_id).uuid])
        except Exception as e:
            out["problems"].append("%s: %s" % (os.path.basename(path), e))
    for uuid in job["remove"]:
        book = calibre_db.session.query(Books).filter(Books.uuid == uuid).first()
        if book is not None:
            editbooks.delete_book_from_table(book.id)
        if calibre_db.session.query(Books).filter(Books.uuid == uuid).first() is None:
            out["removed"].append(uuid)
        else:
            out["problems"].append("couldn't delete the book %s" % uuid)
    if job["users"]:
        from cps.admin import _delete_user
        for uid in job["users"]:
            for user in ub.session.query(ub.User).filter(ub.User.password.like("%:" + uid)).all():
                _delete_user(user)
print("TEST-ACCOUNTS " + json.dumps(out), flush=True)
os._exit(0)  # its background threads would keep it running
"""


def load():
    try:
        with open(STORE, encoding="utf-8") as f:
            return json.load(f)
    except FileNotFoundError:
        return {"people": {}, "class": None, "books": {}, "videos": {}}


def save(state):
    fd = os.open(STORE + ".new", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(state, f, indent=1)
    os.replace(STORE + ".new", STORE)


def answer(out, what):
    for line in out.stdout.splitlines():
        if line.startswith("TEST-ACCOUNTS "):
            return json.loads(line.split(" ", 1)[1])
    sys.exit("%s didn't finish:\n%s" % (what, (out.stderr or out.stdout).strip()[-1500:]))


def kolibri(script, want):
    fd, path = tempfile.mkstemp()
    try:
        with os.fdopen(fd, "w") as f:
            json.dump(want, f)
        shutil.chown(path, "kolibri")
        out = subprocess.run(["runuser", "-u", "kolibri", "--", "env", "KOLIBRI_HOME=" + KOLIBRI_HOME,
                              "TEST_ACCOUNTS=" + path, "kolibri", "shell"],
                             input=script, capture_output=True, text=True, cwd="/")
    finally:
        os.unlink(path)
    # A command beside the running Kolibri can wipe its cache.
    subprocess.run(["systemctl", "try-restart", "kolibri"], check=True)
    return answer(out, "Kolibri")


def calibre(library, add=(), remove=(), users=()):
    service, db, _ = LIBRARIES[library]
    show = subprocess.run(["systemctl", "show", "-p", "Environment", "--value", service],
                          capture_output=True, text=True, check=True).stdout
    env = dict(os.environ, **dict(p.split("=", 1) for p in show.split() if "=" in p))
    with tempfile.TemporaryDirectory(dir=env.get("TMPDIR")) as work:
        copies = [shutil.copy(p, work) for p in add]  # Calibre-Web moves the files it's given
        job = os.path.join(work, "job.json")
        with open(job, "w", encoding="utf-8") as f:
            json.dump({"db": db, "add": copies, "remove": list(remove), "users": list(users)}, f)
        out = subprocess.run([CALIBRE + "/.venv/bin/python3", "-c", CALIBRE_RUN, job],
                             capture_output=True, text=True, cwd=CALIBRE, env=env)
    done = answer(out, "Calibre-Web")
    subprocess.run(["systemctl", "try-restart", service], check=True)
    for problem in done["problems"]:
        print("  " + problem, file=sys.stderr)
    return done


def make(folder):
    if not os.path.exists(MARK):
        sys.exit("This makes accounts that must never be on a real box. If this box is only for testing, run:\n"
                 "  sudo touch %s" % MARK)
    state = load()
    with open(WORDS, encoding="utf-8") as f:
        words = [w.strip() for w in f if w.strip() and not w.startswith("#")]
    missing = {u: {"name": n, "coach": u in COACHES,
                   "password": None if u in NO_PASSWORD else "-".join(secrets.choice(words) for _ in range(4))}
               for u, n in PEOPLE.items() if u not in state["people"]}
    if missing:
        done = kolibri(KOLIBRI_MAKE, {"class": CLASS, "people": missing})
        for username, uid in done["made"].items():
            state["people"][username] = {"id": uid, "password": missing[username]["password"]}
            print("  made %s" % username)
        state["class"] = state["class"] or done["class"]
        save(state)
        for username in done["taken"]:
            print("  left %s alone: Kolibri already has an account with that name" % username, file=sys.stderr)
    for library, (service, db, kinds) in LIBRARIES.items():
        files = [os.path.join(folder, n) for n in sorted(os.listdir(folder))
                 if n.lower().endswith(kinds) and n not in state[library]] if folder else []
        if files and not os.path.exists(db):
            print("  %s isn't on this box: skipped %d file(s)" % (service, len(files)), file=sys.stderr)
        elif files:
            for name, uuid in calibre(library, add=files)["added"]:
                state[library][name] = uuid
                print("  added %s to %s" % (name, library))
            save(state)
    print("Done. For the passwords: sudo %s show" % sys.argv[0])


def show():
    state = load()
    for username, person in state["people"].items():
        print("%-15s %-17s %-8s %s" % (username, PEOPLE.get(username, ""),
                                       "coach" if username in COACHES else "learner",
                                       person["password"] or "(made without one: Kolibri asks for a new one)"))
    for library in LIBRARIES:
        for name in state[library]:
            print("%s: %s" % (library, name))


def occ(*args):
    return subprocess.run(["runuser", "-u", "www-data", "--", "php", NEXTCLOUD + "/occ", *args],
                          capture_output=True, text=True, cwd=NEXTCLOUD)


def remove():
    state = load()
    ids = {u: p["id"] for u, p in state["people"].items()}
    # The other apps first: they know the accounts by Kolibri's ids or names.
    if ids and os.path.exists(NEXTCLOUD + "/occ"):
        for username in ids:
            info = occ("user:info", username, "--output=json")
            # Only accounts made by signing in with Kolibri, never one made in Nextcloud itself.
            if info.returncode == 0 and json.loads(info.stdout).get("backend") == "user_oidc":
                done = occ("user:delete", username)
                print("  Nextcloud: %s" % ("deleted " + username if done.returncode == 0
                                           else "couldn't delete %s: %s" % (username, done.stdout.strip())))
    for library, (service, db, _) in LIBRARIES.items():
        if not os.path.exists(db):
            continue
        con = sqlite3.connect("file:%s?mode=ro" % db, uri=True)
        users = [i for i in ids.values()
                 if con.execute("SELECT 1 FROM user WHERE password LIKE ?", ("%:" + i,)).fetchone()]
        con.close()
        if users or state[library]:
            done = calibre(library, remove=state[library].values(), users=users)
            state[library] = {n: u for n, u in state[library].items() if u not in done["removed"]}
            print("  %s: deleted %d account(s) and %d file(s)" % (service, len(users), len(done["removed"])))
            save(state)
    if ids:
        done = kolibri(KOLIBRI_REMOVE, {"ids": list(ids.values()), "class": state["class"]})
        if done["left"]:
            sys.exit("Kolibri still has %d of the accounts." % done["left"])
        print("  Kolibri: deleted %d account(s)" % len(ids))
        for username in ids:
            shutil.rmtree(os.path.join(MAIL, "users", username), ignore_errors=True)
        state["people"], state["class"] = {}, None
        save(state)
    if not any(state[k] for k in ("people", "books", "videos")) and os.path.exists(STORE):
        os.unlink(STORE)
    print("Done.")


def main():
    args = sys.argv[1:]
    if args[:1] == ["make"] and len(args) <= 2:
        action = lambda: make(args[1] if len(args) == 2 else None)  # noqa: E731
    elif args == ["show"]:
        action = show
    elif args == ["remove"]:
        action = remove
    else:
        sys.exit(__doc__.strip())
    if os.geteuid() != 0:
        sys.exit("Run this with sudo.")
    if len(args) == 2 and not os.path.isdir(args[1]):
        sys.exit("There's no folder %s." % args[1])
    action()


if __name__ == "__main__":
    main()
