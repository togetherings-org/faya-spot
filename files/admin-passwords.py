#!/usr/bin/env python3
"""Faya Spot: the apps' own admin passwords (steps/90-admin-passwords.sh, #17). Runs as root.

    admin-passwords.py make            one new password: four random words
    admin-passwords.py setup           give each app's own admin a password, once
    admin-passwords.py show            what setup made, for the terminal
    admin-passwords.py serve           the Passwords page's helper (127.0.0.1 only)

setup looks at each installed app once. While its admin still has IIAB's published password (read from
IIAB's own files on the box), or has none yet, it gets a password of its own, kept in STORE for the
page. If someone already chose another one, it's left alone. Either way the app is then marked as done
and setup never touches it again, so later changes stay. An app that can't be reached is tried the next time.

serve answers the page only for people who can sign in to IIAB's Admin Console: it hands the encrypted
sign-in to the console's own check, and sends the list back encrypted for that page's key alone. When an
admin asks for it there, it also resets one app's password, whatever it was. Nothing else does.
"""
import base64
import concurrent.futures
import contextlib
import datetime
import fcntl
import glob
import hashlib
import hmac
import json
import os
import re
import secrets
import sqlite3
import subprocess
import sys
import urllib.error
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
STORE = "/etc/faya-spot/admin-passwords.json"
ROLES = "/opt/iiab/iiab/roles"
VIDEOS_FILE = "/etc/faya-spot/calibre-web-videos-admin"
CALIBRE = "/usr/local/calibre-web-py3/.venv/bin/python3"
JUPYTER = "/opt/iiab/jupyterhub"
GITEA_DB = "/library/gitea/data/gitea.db"
MUNIN = "/etc/munin/munin-htpasswd"


class Unavailable(Exception):
    """The app can't be asked right now."""


def make():
    with open(os.path.join(HERE, "passphrase-words.txt"), encoding="utf-8") as f:
        words = [w.strip() for w in f if w.strip() and not w.startswith("#")]
    while True:
        password = "-".join(secrets.choice(words) for _ in range(4))
        if len(password) > 15:
            return password


def run(cmd, data=None, env=None, cwd="/"):
    try:
        out = subprocess.run(cmd, input=data, capture_output=True, text=True, timeout=90, cwd=cwd,
                             env=dict(os.environ, **(env or {})))
    except (OSError, subprocess.TimeoutExpired) as e:
        raise Unavailable(type(e).__name__) from e
    if out.returncode != 0:
        # Never the output itself: it could hold a password.
        raise Unavailable("%s ended with %d" % (os.path.basename(cmd[0]), out.returncode))
    return out.stdout.strip()


def answer(text):
    """The last line of a check: the number of the password that works, "none", or "missing"."""
    last = text.splitlines()[-1] if text else ""
    if last in ("none", "missing", "done"):
        return last
    if last.isdigit():
        return int(last)
    raise Unavailable("no clear answer")


def published(*patterns):
    """Passwords IIAB publishes, from its roles' files: (file, setting) pairs."""
    found = []
    for path, name in patterns:
        try:
            with open(path, encoding="utf-8") as f:
                text = f.read()
        except OSError:
            continue
        for value in re.findall(r"^\s*(?:#\s*)?%s\s*[:=]\s*[\"']?([^\s\"'#{]+)" % name, text, re.M):
            if value not in found:
                found.append(value)
    return found


# Each app: check(passwords) gives the number of the one that works, "none", or "missing" (no such
# account); set(password) sets it.
class App:
    user = "Admin"
    path = ""
    creates = False  # there's no admin until someone makes one

    def defaults(self):
        return []

    def on(self):
        return True


class Kolibri(App):
    id, name, path = "kolibri", "Lessons (Kolibri)", "/kolibri/"
    CHECK = """
import json, os, sqlite3, sys
import kolibri
sys.path.insert(0, os.path.join(os.path.dirname(kolibri.__file__), "dist"))
from django.conf import settings
settings.configure()
from django.contrib.auth.hashers import check_password
q = json.load(sys.stdin)
db = sqlite3.connect("file:/library/kolibri/db.sqlite3?mode=ro", uri=True, timeout=20)
row = db.execute("SELECT u.password FROM kolibriauth_facilityuser u JOIN device_devicepermissions d ON d.user_id = u.id"
                 " WHERE d.is_superuser = 1 AND u.username = ? AND u.date_deleted IS NULL", (q["user"],)).fetchone()
print("missing" if row is None else next((i for i, p in enumerate(q["passwords"]) if check_password(p, row[0])), "none"))
"""
    SET = """
import os
from kolibri.core.auth.models import FacilityUser
u = FacilityUser.objects.get(username=os.environ["FAYA_USER"], devicepermissions__is_superuser=True)
u.set_password(os.environ["FAYA_PASSWORD"])
u.save()
print("done")
"""

    def installed(self):
        return os.path.exists("/library/kolibri/db.sqlite3")

    def defaults(self):
        return published((ROLES + "/kolibri/defaults/main.yml", "kolibri_admin_password"))

    def check(self, passwords):
        return answer(run(["runuser", "-u", "kolibri", "--", "python3", "-c", self.CHECK],
                          json.dumps({"user": self.user, "passwords": passwords})))

    def set(self, password):
        out = run(["runuser", "-u", "kolibri", "--", "kolibri", "manage", "shell", "-c", self.SET],
                  env={"KOLIBRI_HOME": "/library/kolibri", "FAYA_USER": self.user, "FAYA_PASSWORD": password})
        if "done" not in out.splitlines():
            raise Unavailable("Kolibri didn't confirm")
        # Kolibri's commands can wipe the running Kolibri's cache.
        run(["systemctl", "try-restart", "kolibri"])


class PhpApp(App):
    def ask(self, action, passwords):
        return answer(run(["runuser", "-u", "www-data", "--"] + self.command(action),
                          json.dumps({"user": self.user, "passwords": passwords}), cwd=self.folder()))

    def command(self, action):
        return ["php", os.path.join(HERE, "admin-passwords.php"), self.id, self.folder(), action]

    def installed(self):
        return bool(self.folder())

    def check(self, passwords):
        return self.ask("check", passwords)

    def set(self, password):
        if self.ask("set", [password]) != "done":
            raise Unavailable("it didn't confirm")


class Nextcloud(PhpApp):
    id, name, path = "nextcloud", "Files (Nextcloud)", "/nextcloud/"

    def folder(self):
        return "/library/www/nextcloud" if os.path.exists("/library/www/nextcloud/config/config.php") else ""

    def defaults(self):
        return published((ROLES + "/nextcloud/defaults/main.yml", "nextcloud_admin_password"))


class Moodle(PhpApp):
    id, name, path, user = "moodle", "Courses (Moodle)", "/moodle/", "admin"

    def folder(self):
        return "/opt/iiab/moodle" if os.path.exists("/opt/iiab/moodle/config.php") else ""

    def defaults(self):
        return published((ROLES + "/moodle/templates/moodle_installer.j2", r"[^\n]*--adminpass"))


class MediaWiki(PhpApp):
    id, name, path = "mediawiki", "Wiki (MediaWiki)", "/mediawiki/"

    def folder(self):
        found = [os.path.dirname(p) for p in sorted(glob.glob("/library/mediawiki*/LocalSettings.php"))]
        return found[-1] if found else ""

    def command(self, action):
        return ["php", "maintenance/run.php", os.path.join(HERE, "admin-passwords-mediawiki.php"), action]

    def defaults(self):
        return published((ROLES + "/mediawiki/defaults/main.yml", "mediawiki_admin_user_password"))

    def on(self):
        return bool(glob.glob("/etc/nginx/conf.d/mediawiki*.conf"))


class Calibre(App):
    CHECK = """
import json, sqlite3, sys
from werkzeug.security import check_password_hash, generate_password_hash
q = json.load(sys.stdin)
db = sqlite3.connect(q["db"], timeout=30)
row = db.execute("SELECT password FROM user WHERE name = ?", (q["user"],)).fetchone()
if row is None:
    print("missing")
elif q["set"]:
    db.execute("UPDATE user SET password = ? WHERE name = ?", (generate_password_hash(q["passwords"][0]), q["user"]))
    db.commit()
    print("done")
else:
    print(next((i for i, p in enumerate(q["passwords"]) if check_password_hash(row[0], p)), "none"))
"""

    def installed(self):
        return os.path.exists(self.db) and os.path.exists(CALIBRE)

    def ask(self, passwords, setting):
        return answer(run([CALIBRE, "-c", self.CHECK], json.dumps(
            {"db": self.db, "user": self.user, "passwords": passwords, "set": setting})))

    def check(self, passwords):
        return self.ask(passwords, False)

    def set(self, password):
        if self.ask([password], True) != "done":
            raise Unavailable("it didn't confirm")


class CalibreBooks(Calibre):
    id, name, path = "calibre-books", "Books (Calibre-Web)", "/books/"
    db = "/library/calibre-web/config/app.db"

    def defaults(self):
        return published((ROLES + "/calibre-web/defaults/main.yml", "calibreweb_admin_password"))


class CalibreVideos(Calibre):
    """Ours (steps/80-calibre-web-videos.sh), which gives it a random password when it's made."""
    id, name, path = "calibre-videos", "Videos (Calibre-Web)", "/videos/"
    db = "/library/calibre-web-videos/config/app.db"

    def defaults(self):
        try:
            with open(VIDEOS_FILE, encoding="utf-8") as f:
                return re.findall(r"password (\S+)\s*$", f.read())
        except OSError:
            return []

    def set(self, password):
        super().set(password)
        try:
            with open(VIDEOS_FILE, encoding="utf-8") as f:
                text = f.read()
        except OSError:
            return
        write(VIDEOS_FILE, re.sub(r"password \S+\s*$", lambda m: "password %s\n" % password, text))


class Munin(App):
    id, name, path = "munin", "Munin", "/munin/"

    def installed(self):
        return os.path.exists(MUNIN)

    def defaults(self):
        return published((ROLES + "/munin/defaults/main.yml", "munin_password"))

    def lines(self):
        with open(MUNIN, encoding="utf-8") as f:
            return f.read().splitlines()

    def check(self, passwords):
        for line in self.lines():
            name, _, stored = line.partition(":")
            if name == self.user:
                parts = stored.split("$")
                if len(parts) < 4 or parts[1] != "apr1":
                    return "none"
                for i, p in enumerate(passwords):
                    if run(["openssl", "passwd", "-apr1", "-salt", parts[2], "-stdin"], p) == stored:
                        return i
                return "none"
        return "missing"

    def set(self, password):
        stored = run(["openssl", "passwd", "-apr1", "-stdin"], password)
        lines = ["%s:%s" % (self.user, stored) if x.split(":")[0] == self.user else x for x in self.lines()]
        with open(MUNIN, "w", encoding="utf-8") as f:  # in place, to keep its owner and permissions
            f.write("\n".join(lines) + "\n")


class Gitea(App):
    """Whoever registers first becomes Gitea's admin, so it gets one. "Admin" is a name Gitea keeps
    for itself."""
    id, name, path, user, creates = "gitea", "Code projects (Gitea)", "/gitea/", "box-admin", True

    def installed(self):
        return os.path.exists(GITEA_DB) and os.path.exists("/library/gitea/gitea")

    def check(self, passwords):
        db = sqlite3.connect("file:%s?mode=ro" % GITEA_DB, uri=True, timeout=20)
        try:
            row = db.execute("SELECT passwd, salt, passwd_hash_algo FROM user WHERE name = ?", (self.user,)).fetchone()
            if row is None:
                # Someone else's account is the admin already.
                return "none" if db.execute("SELECT 1 FROM user WHERE is_admin = 1").fetchone() else "missing"
        except sqlite3.Error as e:
            raise Unavailable("its database can't be read") from e
        finally:
            db.close()
        algo = row[2].split("$")
        if algo[0] != "pbkdf2":
            raise Unavailable("a kind of password we don't know")
        rounds, size = (int(algo[1]), int(algo[2])) if len(algo) == 3 else (10000, 50)
        try:
            salt = bytes.fromhex(row[1])
        except ValueError:
            salt = row[1].encode()
        for i, p in enumerate(passwords):
            if hmac.compare_digest(hashlib.pbkdf2_hmac("sha256", p.encode(), salt, rounds, size).hex(), row[0]):
                return i
        return "none"

    def set(self, password):
        if not self.exists():
            host = run(["hostname", "--fqdn"]) or "box.lan"
            what = ["create", "--admin", "--email", "%s@%s" % (self.user, host)]
        else:
            what = ["change-password"]
        run(["runuser", "-u", "gitea", "--", "/library/gitea/gitea", "-c", "/etc/gitea/app.ini", "admin", "user"]
            + what + ["--username", self.user, "--must-change-password=false", "--password", password],
            env={"GITEA_WORK_DIR": "/library/gitea", "HOME": "/home/gitea", "USER": "gitea"}, cwd="/library/gitea")

    def exists(self):
        with contextlib.closing(sqlite3.connect("file:%s?mode=ro" % GITEA_DB, uri=True, timeout=20)) as db:
            return db.execute("SELECT 1 FROM user WHERE name = ?", (self.user,)).fetchone() is not None

    def on(self):
        return subprocess.run(["systemctl", "is-active", "-q", "gitea"], check=False).returncode == 0


class JupyterHub(App):
    """Its "admin" has no password until someone signs in with one, so it gets one."""
    id, name, path, user, creates = "jupyterhub", "Coding (JupyterHub)", "/jupyterhub/", "admin", True
    CODE = """
import dbm, json, os, sys
import bcrypt
q = json.load(sys.stdin)
os.umask(0o077)
if q["set"]:
    with dbm.open(q["db"], "c", 0o600) as db:
        db[q["user"].encode()] = bcrypt.hashpw(q["passwords"][0].encode(), bcrypt.gensalt())
    print("done")
else:
    stored = None
    if dbm.whichdb(q["db"]):
        with dbm.open(q["db"], "r") as db:
            stored = db.get(q["user"].encode(), None)
    if stored is None:
        print("missing")
    else:
        print(next((i for i, p in enumerate(q["passwords"]) if bcrypt.hashpw(p.encode(), stored) == stored), "none"))
"""

    def installed(self):
        return os.path.exists(JUPYTER + "/bin/python3") and os.path.isdir(JUPYTER + "/etc")

    def ask(self, passwords, setting):
        return answer(run([JUPYTER + "/bin/python3", "-c", self.CODE], json.dumps(
            {"db": JUPYTER + "/etc/passwords.dbm", "user": self.user, "passwords": passwords, "set": setting})))

    def check(self, passwords):
        return self.ask(passwords, False)

    def set(self, password):
        if self.ask([password], True) != "done":
            raise Unavailable("it didn't confirm")

    def on(self):
        return subprocess.run(["systemctl", "is-active", "-q", "jupyterhub"], check=False).returncode == 0


APPS = [Kolibri(), Moodle(), Nextcloud(), CalibreBooks(), CalibreVideos(), MediaWiki(), Gitea(), JupyterHub(), Munin()]


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    fd = os.open(path + ".new", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(text)
        f.flush()
        os.fsync(f.fileno())
    os.chmod(path + ".new", 0o600)
    os.replace(path + ".new", path)


def load():
    try:
        with open(STORE, encoding="utf-8") as f:
            return json.load(f)
    except FileNotFoundError:
        return {}


def save(store):
    write(STORE, json.dumps(store, indent=1, sort_keys=True) + "\n")


@contextlib.contextmanager
def alone():
    """One change at a time: setup and the page's helper are separate programs."""
    with open("/run/faya-spot-admin-passwords.lock", "w", encoding="utf-8") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        yield


def setup():
    """Each app once. Prints a line for each, without passwords."""
    with alone():
        setup_apps()


def setup_apps():
    store = load()
    today = datetime.date.today().isoformat()
    for app in APPS:
        entry = store.get(app.id)
        if entry and entry["state"] in ("ours", "kept"):
            continue
        if not app.installed():
            continue
        try:
            defaults = app.defaults()
            if not defaults and not app.creates:
                raise Unavailable("IIAB's published password wasn't found")
            # A password from a run that was cut off counts as ours if it works.
            tried = [entry["password"]] if entry else []
            works = app.check(tried + defaults)
            if tried and works == 0:
                store[app.id]["state"] = "ours"
                save(store)
                print("%s: its admin has its own password now" % app.name)
                continue
            if works == "none" or (works == "missing" and not app.creates):
                store[app.id] = {"user": app.user, "password": None, "state": "kept", "date": today}
                save(store)
                print("%s: someone already chose its admin's password, so it stays" % app.name)
                continue
            password = make()
            # Written down first, so a power cut can't leave a password nobody knows.
            store[app.id] = {"user": app.user, "password": password, "state": "setting", "date": today}
            save(store)
            app.set(password)
            if app.check([password]) != 0:
                raise Unavailable("the new password doesn't work")
            store[app.id]["state"] = "ours"
            save(store)
            print("%s: its admin has its own password now" % app.name)
        except Unavailable as e:
            print("%s: couldn't set its admin's password (%s), so the next run tries again" % (app.name, e))


def shadow_matches(user, passwords):
    """Whether a Linux account still has one of these passwords."""
    try:
        with open("/etc/shadow", encoding="utf-8") as f:
            stored = dict(line.split(":")[:2] for line in f)[user]
    except (OSError, KeyError):
        return False
    if not stored.startswith("$"):
        return False
    return any(run(["perl", "-e", "print crypt($ENV{FAYA_P}, $ENV{FAYA_H})"], env={"FAYA_P": p, "FAYA_H": stored})
               == stored for p in passwords)


def console_warnings():
    """The Linux accounts that open the Admin Console and still have a published password."""
    known = published(("/opt/iiab/iiab/vars/default_vars.yml", "iiab_admin_published_pwd")) + ["raspberry"]
    users = published(("/etc/iiab/local_vars.yml", "iiab_admin_user")) or ["iiab-admin"]
    return [u for u in dict.fromkeys(users[:1] + ["pi", "iiab-admin"]) if shadow_matches(u, known)]


def status(app, entry):
    row = {"id": app.id, "name": app.name, "user": entry["user"], "path": app.path, "on": app.on()}
    # "next" is only there if a reset was cut off: either password could be the one that works.
    ours = [entry[k] for k in ("password", "next") if entry.get(k)]
    try:
        works = app.check(ours + (app.defaults() if app.id != "calibre-videos" else []))
        if isinstance(works, int):
            return dict(row, state="works", password=ours[works]) if works < len(ours) else dict(row, state="published")
        return dict(row, state="changed")
    except Unavailable:
        return dict(row, state="unchecked", password=ours[0]) if ours else dict(row, state="changed")


def listing():
    store = load()
    apps = [(a, store[a.id]) for a in APPS if a.id in store and a.installed()]
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        rows = list(pool.map(lambda x: status(*x), apps))
    return {"apps": rows, "warnings": console_warnings()}


def reset(app_id):
    """A new password for one app's admin, whatever it had. Returns its row, as in the list."""
    with alone():
        store = load()
        app = next((a for a in APPS if a.id == app_id and a.id in store and a.installed()), None)
        if app is None:
            raise Unavailable("no such app")
        entry = store[app.id]
        # Written down before it's set, as in setup.
        entry["next"] = make()
        save(store)
        app.set(entry["next"])
        if app.check([entry["next"]]) != 0:
            raise Unavailable("the new password doesn't work")
        entry.update(password=entry.pop("next"), state="ours", user=app.user, date=datetime.date.today().isoformat())
        save(store)
        return status(app, entry)


def show():
    store = load()
    for app in APPS:
        entry = store.get(app.id)
        if entry and entry["password"]:
            print("  %-24s %-10s %s" % (app.name, entry["user"], entry["password"]))


def serve():
    from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
    from nacl.public import Box, PrivateKey, PublicKey

    console = os.environ.get("FAYA_CONSOLE_LOGIN", "http://127.0.0.1/iiab-cmd-service/auth/login")
    names = ("X-IIAB-Credentials", "X-IIAB-Nonce", "X-IIAB-ClientKey")

    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, *args):
            return None  # so being sent to another page never counts as a sign-in

    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect)

    class Handler(BaseHTTPRequestHandler):
        def reply(self, code, body=b""):
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

        def do_POST(self):
            headers = {n: self.headers.get(n, "") for n in names}
            if self.path not in ("/admin/passwords/list", "/admin/passwords/reset") or any(not v or len(v) > 1000 for v in headers.values()):
                self.reply(400)
                return
            try:
                page = PublicKey(base64.b64decode(headers["X-IIAB-ClientKey"], validate=True))
            except (ValueError, TypeError):
                self.reply(400)
                return
            try:
                ask = urllib.request.Request(console, headers=dict(headers, Host=self.headers.get("Host", "localhost")))
                with opener.open(ask, timeout=60) as r:
                    # The console answers a good sign-in with 200 and plain text, which can be empty, and a
                    # bad one with 403. Any other answer isn't the console's.
                    ok = r.status == 200 and r.headers.get_content_type() == "text/plain"
            except urllib.error.HTTPError as e:
                self.reply(403 if e.code == 403 else 502)
                return
            except OSError:
                self.reply(502)
                return
            if not ok:
                self.reply(403)
                return
            try:
                found = listing() if self.path.endswith("/list") else reset(self.headers.get("X-Faya-App", ""))
            except Unavailable as e:
                print("couldn't reset a password: %s" % e, file=sys.stderr, flush=True)
                self.reply(503)
                return
            key = PrivateKey.generate()
            box = Box(key, page).encrypt(json.dumps(found).encode())
            self.reply(200, json.dumps({
                "key": base64.b64encode(bytes(key.public_key)).decode(),
                "nonce": base64.b64encode(box.nonce).decode(),
                "box": base64.b64encode(box.ciphertext).decode()}).encode())

        def log_message(self, *args):
            pass

    ThreadingHTTPServer(("127.0.0.1", int(os.environ.get("FAYA_ADMIN_PASSWORDS_PORT", "8921"))), Handler).serve_forever()


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) == 2 else ""
    if what == "make":
        print(make())
    elif what in ("setup", "show", "serve"):
        {"setup": setup, "show": show, "serve": serve}[what]()
    else:
        sys.exit("usage: admin-passwords.py make|setup|show|serve")
