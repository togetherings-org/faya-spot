"""Calibre in Calibre-Web's settings, for steps/76-calibre.sh.

    calibre-settings.py on|off DATABASE SAVED [ROOT]

DATABASE is Calibre-Web's settings (app.db). SAVED is where the settings from before are kept, to put back later. ROOT is
for test mode: the folder that stands in for /.

It prints what it did. It ends with 0 if it changed something, 10 if there was nothing to change, 11 if Calibre isn't
installed, and 12 if Calibre-Web hasn't made these settings yet."""
import json
import os
import sqlite3
import sys

FOLDER = "/usr/bin"         # where Debian's package, which IIAB installs, puts Calibre
OURS = {"config_binariesdir": FOLDER, "config_converterpath": FOLDER + "/ebook-convert", "config_embed_metadata": 0}
LOCATION = ("config_binariesdir", "config_converterpath")
NOTHING, NO_CALIBRE, NOT_READY = 10, 11, 12


def change(db, new):
    if new:
        db.execute("UPDATE settings SET " + ", ".join(k + " = ?" for k in new), list(new.values()))
        db.commit()


def turn_on(db, now, saved):
    new = {}
    if not now["config_binariesdir"] and (now["config_converterpath"] or "") in ("", OURS["config_converterpath"]):
        new.update({k: OURS[k] for k in LOCATION})
    # Off only with the location, or the first time, so an admin can turn it on again.
    if now["config_embed_metadata"] and (new or not os.path.exists(saved)):
        new["config_embed_metadata"] = 0
    if not os.path.exists(saved):
        os.makedirs(os.path.dirname(saved), exist_ok=True)
        with open(saved, "w") as f:
            json.dump({k: now[k] for k in new}, f)
    change(db, new)
    if "config_binariesdir" in new:
        print("  Calibre is in " + FOLDER)
    if "config_embed_metadata" in new:
        print("  downloads no longer wait for Calibre to add each book's details")
    return 0 if new else NOTHING


def turn_off(db, now, saved):
    if not os.path.exists(saved):
        return NOTHING
    with open(saved) as f:
        before = json.load(f)
    # Only what's still ours: an admin may have changed the rest.
    change(db, {k: v for k, v in before.items() if now[k] == OURS[k]})
    os.remove(saved)
    print("  settings for Calibre put back")
    return 0


def main(what, database, saved, root=""):
    db = sqlite3.connect(database)
    columns = {row[1] for row in db.execute("PRAGMA table_info(settings)")}
    row = db.execute("SELECT %s FROM settings" % ", ".join(OURS)).fetchone() if columns.issuperset(OURS) else None
    if row is None:
        return NOT_READY
    now = dict(zip(OURS, row))
    installed = all(os.access(root + FOLDER + "/" + name, os.X_OK) for name in ("ebook-convert", "calibredb"))
    if what == "on" and installed:
        return turn_on(db, now, saved)
    done = turn_off(db, now, saved)
    return NO_CALIBRE if what == "on" and done == NOTHING else done


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
