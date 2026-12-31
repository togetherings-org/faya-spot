#!/usr/bin/env python3
"""The home page's starting groups (#13): written into IIAB's menu.json, and its tiles' titles into
IIAB's tile files (menu-defs), the way the Admin Console's menu editor writes them. Run by
steps/86-home-page.sh.

    home-groups.py apply|reset|remove ROOT LAYOUT ICONS HAVE LIBRARY

Set once, then the admin's: the script keeps a fingerprint of each file it writes. While a file still
matches it (nobody has changed it since), the script may write it again, so changes to the layout
reach the box; once someone changes it (the Admin Console, or IIAB adding a new app), the script
leaves it alone. "reset" writes the layout again anyway, keeping a copy of menu.json first.
"remove" puts back the files as they were before, where nobody has changed them since.
Kiwix sites added to the box since get a place too, by their kind, while the menu is still ours.
HAVE lists what's installed for the new tiles ("videos games pdf-tools apps chat email awstats munin").
LIBRARY is Calibre-Web's address on this box, such as /library; the layout has it as "books/".
Exits 0 when it changed something, 3 when it didn't.
Kolibri's and Sugarizer's pictures come from the apps on the box, so they match the apps, and we keep no copies here
(files/home-icons/README.md says whose each picture is).
"""
import hashlib
import json
import os
import shutil
import sys
import time
import xml.etree.ElementTree

action, root, layout_path, icons_dir, have, library = sys.argv[1:7]
have = set(have.split())
root = root.rstrip("/")
www = root + "/library/www/html"
menu_path = www + "/home/menu.json"
defs_dir = www + "/js-menu/menu-files/menu-defs"
images_dir = www + "/js-menu/menu-files/images"
state_dir = root + "/var/lib/faya-spot/home-page"
state_path = state_dir + "/state.json"
changed = False


def say(text):
    print("  " + text)


def sha(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def sha_file(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def write(path, text):
    global changed
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    changed = True


def dumps(data):
    # As IIAB writes them: two spaces, letters as they are, and a newline at the end.
    return json.dumps(data, indent=2, ensure_ascii=False) + "\n"


def show(path):
    return path[len(root):] if root else path


def load_state():
    try:
        return json.loads(read(state_path))
    except (OSError, ValueError):
        return {}


def save_state(state):
    os.makedirs(state_dir, exist_ok=True)
    text = dumps(state)
    if not os.path.exists(state_path) or read(state_path) != text:
        with open(state_path, "w", encoding="utf-8") as f:
            f.write(text)


def put_picture(source, name, icons):
    """Copy a picture beside IIAB's tiles' pictures, unless someone changed the one there. True when it's there."""
    path = images_dir + "/" + name
    if os.path.exists(path) and (name not in icons or sha_file(path) != icons[name]):
        return True  # someone else's, or changed since
    if not os.path.exists(path) or sha_file(path) != sha_file(source):
        global changed
        os.makedirs(images_dir, exist_ok=True)
        shutil.copyfile(source, path)
        os.chmod(path, 0o644)
        changed = True
        say("picture %s" % name)
    icons[name] = sha_file(path)
    return True


def app_picture(place):
    """A picture that comes with an app on the box: a full address, or a file in a Python package. None if it's not there."""
    if place.startswith("/"):
        paths = [root + place]
    else:
        folders = [p for p in sys.path if p.endswith("-packages")] + ["/usr/lib/python3/dist-packages"]
        paths = ["%s%s/%s" % (root, folder, place) for folder in folders]
    for path in paths:
        if os.path.isfile(path) and os.path.getsize(path):
            return path
    return None


def with_picture(tile, icons):
    """The tile's words, and its picture if the box has it. Without one, the tile keeps IIAB's."""
    tile = dict(tile)
    logo, place = tile.pop("logo_url", None), tile.pop("logo_from", None)
    if not logo:
        return tile
    there = os.path.exists(images_dir + "/" + logo)
    if place:
        # If an update of the app moves its picture, our last copy of it stays.
        source = app_picture(place)
        there = put_picture(source, logo, icons) if source else there and logo in icons
    elif logo.startswith("faya-spot-"):
        there = put_picture(icons_dir + "/" + logo, logo, icons)
    return dict(tile, logo_url=logo) if there else tile


def new_sites(menu, lang):
    """Kiwix sites on the box that no tile in the menu is for: their tiles' names. IIAB has tiles for many;
    for another, this writes one the way IIAB does, with the site's own title."""
    try:
        sites = json.loads(read(www + "/common/assets/zim_version_idx.json"))
    except (OSError, ValueError):
        return []
    tiles = {}
    for file in sorted(os.listdir(defs_dir)) if os.path.isdir(defs_dir) else []:
        if file.endswith(".json"):
            try:
                tile = json.loads(read(defs_dir + "/" + file))
            except (OSError, ValueError):
                continue
            if isinstance(tile, dict) and tile.get("zim_name"):
                tiles[file[:-5]] = tile
    there = [tiles[i]["zim_name"] for k in menu if k.startswith("menu_items_") for i in menu[k] or [] if i in tiles]
    names = []
    for zim, about in sorted(sites.items()):
        if zim in there or zim == "test":
            continue
        name = "%s-%s" % (about.get("language") or lang, zim.replace(".", "_"))
        if tiles.get(name, {}).get("zim_name") != zim:
            path = "%s/%s.json" % (defs_dir, name)
            if os.path.exists(path):
                continue  # a tile for something else
            book = None
            try:
                for b in xml.etree.ElementTree.parse(root + "/library/zims/library.xml").iter("book"):
                    if b.get("path", "").endswith("/%s.zim" % about.get("file_name")):
                        book = b
            except (OSError, xml.etree.ElementTree.ParseError):
                pass
            if book is None:
                continue  # Kiwix doesn't have it yet
            # The icon of IIAB's tile for the same site in the same language (such as wiktionary_en).
            like = "_".join(zim.split("_")[:2])
            logos = [t.get("logo_url") for _, t in sorted(tiles.items()) if t["zim_name"].startswith(like) and t.get("logo_url")]
            write(path, dumps({
                "name": name, "lang": about.get("language") or lang, "intended_use": "zim", "zim_name": zim,
                "start_url": "", "title": book.get("title") or zim, "logo_url": logos[0] if logos else "",
                "description": book.get("description") or "", "extra_description": "", "extra_html": "",
                "footnote": "", "edit_status": "generated", "change_ref": "faya-spot", "upload_flag": False,
                "download_flag": False}))
            say("tile %s: %s" % (name, book.get("title") or zim))
        names.append(name)
    return names


def apply(reset):
    global changed
    layout = json.loads(read(layout_path))
    for tile in list(layout["tiles"].values()) + list(layout["new_tiles"].values()):
        if tile.get("start_url", "").startswith("books/"):
            tile["start_url"] = library.strip("/") + tile["start_url"][len("books"):]
    state = load_state()
    if not os.path.exists(menu_path):
        say("no home page menu (%s), skipped" % show(menu_path))
        return
    menu_text = read(menu_path)
    menu = json.loads(menu_text)
    lang = menu.get("menu_lang", "en")
    defs = state.setdefault("defs", {})
    icons = state.setdefault("icons", {})
    originals = state_dir + "/original-defs"

    # IIAB adds the apps it doesn't find in its first group there, even when they're in another, so
    # take those copies out again. When IIAB added nothing else, the menu is ours again.
    lists = [k for k in menu if k.startswith("menu_items_") and k.rsplit("_", 1)[1].isdigit()]
    if menu.get("multi_tab") and "menu_items_1" in menu and len(lists) > 1:
        others = set(i for k in lists if k != "menu_items_1" for i in menu.get(k) or [])
        tidy = [i for i in menu["menu_items_1"] if i not in others]
        if tidy != menu["menu_items_1"]:
            menu["menu_items_1"] = tidy
            menu_text_tidy = dumps(menu)
            write(menu_path, menu_text_tidy)
            say("home page groups: took out the copies of apps IIAB added again to %s" % layout["tab_names"][0])
            menu_text = menu_text_tidy

    first = "menu_sha" not in state
    ours = first or reset or sha(menu_text) == state["menu_sha"]
    added = new_sites(menu, lang) if ours else []

    # Existing tiles: a new title and description (and Nextcloud's address), on top of IIAB's own;
    # Kiwix's sites by the start of their zim_name.
    tiles = dict(layout["tiles"])
    in_menu = [menu.get(k) or [] for _, k in sorted((int(k.rsplit("_", 1)[1]), k) for k in lists)]
    for some in in_menu + [added]:
        for item in some:
            try:
                zim = json.loads(read("%s/%s.json" % (defs_dir, item))).get("zim_name") or ""
            except (OSError, ValueError):
                continue
            for prefix, tile in layout["zim_tiles"].items():
                if zim.startswith(prefix) and item.startswith(lang + "-"):
                    tiles[item[len(lang) + 1:]] = tile
    for short, tile in tiles.items():
        name = lang + "-" + short
        path = "%s/%s.json" % (defs_dir, name)
        if not os.path.exists(path):
            continue
        current = read(path)
        record = defs.get(name)
        if record and sha(current) != record["sha"] and not reset:
            continue  # changed by an admin since: theirs now
        backup = "%s/%s.json" % (originals, name)
        if not os.path.exists(backup):
            os.makedirs(originals, exist_ok=True)
            shutil.copyfile(path, backup)
        data = json.loads(read(backup))
        data.update(with_picture(tile, icons))
        # As the Admin Console marks a tile it changed, so IIAB's updates of its tiles keep ours.
        data.update({"edit_status": "local_change", "change_ref": "faya-spot", "upload_flag": False,
                     "download_flag": False})
        text = dumps(data)
        if text != current:
            write(path, text)
            say("tile %s: %s" % (name, tile["title"]))
        defs[name] = {"sha": sha(text), "created": False}

    # New tiles for apps IIAB has no tile for, each only while its app is there.
    for short, tile in layout["new_tiles"].items():
        name = lang + "-" + short
        path = "%s/%s.json" % (defs_dir, name)
        record = defs.get(name)
        exists = os.path.exists(path)
        if exists and (not record or (sha(read(path)) != record["sha"] and not reset)):
            continue  # someone else's, or changed by an admin since
        logo = tile["logo_url"]
        if tile["needs"] not in have:
            if exists and record:
                os.remove(path)
                changed = True
                say("removed tile %s (its app isn't here)" % name)
            defs.pop(name, None)
            continue
        data = {"name": name, "lang": lang, "intended_use": "webroot", "start_url": tile["start_url"],
                "title": tile["title"], "logo_url": logo, "description": tile["description"],
                "extra_description": "", "extra_html": "", "footnote": "", "edit_status": "local_change",
                "change_ref": "faya-spot", "upload_flag": False, "download_flag": False}
        text = dumps(data)
        if not exists or read(path) != text:
            write(path, text)
            say("tile %s: %s" % (name, tile["title"]))
        defs[name] = {"sha": sha(text), "created": True}
        put_picture(icons_dir + "/" + logo, logo, icons)

    # The menu itself.
    if first and not os.path.exists(state_dir + "/original-menu.json"):
        os.makedirs(state_dir, exist_ok=True)
        with open(state_dir + "/original-menu.json", "w", encoding="utf-8") as f:
            f.write(menu_text)
    if not ours:
        say("home page groups: changed since (in the Admin Console, or by IIAB), left as they are")
        save_state(state)
        return
    if reset and not first and sha(menu_text) != state["menu_sha"]:
        keep = state_dir + "/menu-before-reset-%s.json" % time.strftime("%Y%m%d-%H%M%S")
        with open(keep, "w", encoding="utf-8") as f:
            f.write(menu_text)
        say("kept a copy of the menu as it was: %s" % show(keep))

    lists = sorted((int(k.rsplit("_", 1)[1]), k) for k in menu
                   if k.startswith("menu_items_") and k.rsplit("_", 1)[1].isdigit())
    items = []
    for _, key in lists:
        for item in menu.get(key) or []:
            if item not in items:
                items.append(item)
    if reset and os.path.exists(state_dir + "/original-menu.json"):
        # Also the apps IIAB's menu had at first, in case someone took them out since.
        try:
            first_menu = json.loads(read(state_dir + "/original-menu.json"))
        except ValueError:
            first_menu = {}
        for key in sorted(k for k in first_menu if k.startswith("menu_items_")):
            for item in first_menu.get(key) or []:
                if item not in items:
                    items.append(item)
    items += [name for name in added if name not in items]
    for name, record in defs.items():
        if record["created"] and name not in items:
            items.append(name)

    def short(item):
        return item.split("-", 1)[1] if "-" in item else item

    def use(item):
        try:
            return json.loads(read("%s/%s.json" % (defs_dir, item))).get("intended_use", "")
        except (OSError, ValueError):
            return ""

    order = layout["order"]
    groups = {}
    for index, item in enumerate(items):
        s = short(item)
        if s in layout["hide"] or not os.path.exists("%s/%s.json" % (defs_dir, item)):
            continue  # IIAB's samples, and tiles whose file is gone
        kind = use(item)
        group = layout["place"].get(s) or layout["place_by_use"].get(kind) or 1
        if s in order:
            rank = order.index(s)
        elif kind == "zim":
            rank = order.index("@zim")
        else:
            rank = len(order)
        groups.setdefault(group, []).append((rank, index, item))
    for key in [k for _, k in lists]:
        del menu[key]
    menu["multi_tab"] = True
    menu["tab_names"] = layout["tab_names"]
    menu["tab_order"] = layout["tab_order"]
    menu["tab_start_closed"] = layout["tab_start_closed"]
    for n in range(1, len(layout["tab_names"]) + 1):
        menu["menu_items_%d" % n] = [item for _, _, item in sorted(groups.get(n, []))]
    text = dumps(menu)
    if text != menu_text:
        write(menu_path, text)
        say("home page groups: " + ", ".join(
            "%s (%d)" % (layout["tab_names"][n - 1], len(groups.get(n, []))) for n in layout["tab_order"]))
    state["menu_sha"] = sha(text)
    save_state(state)


def remove():
    global changed
    state = load_state()
    if not state:
        return
    original = state_dir + "/original-menu.json"
    if "menu_sha" in state and os.path.exists(menu_path) and os.path.exists(original):
        if sha(read(menu_path)) == state["menu_sha"]:
            write(menu_path, read(original))
            say("home page groups: put back IIAB's menu as it was")
        else:
            say("home page groups: changed since (in the Admin Console, or by IIAB), left as they are")
    for name, record in state.get("defs", {}).items():
        path = "%s/%s.json" % (defs_dir, name)
        if not os.path.exists(path):
            continue
        if sha(read(path)) != record["sha"]:
            say("tile %s: changed since, left as it is" % name)
            continue
        if record["created"]:
            os.remove(path)
            changed = True
            say("removed tile %s" % name)
        else:
            backup = "%s/original-defs/%s.json" % (state_dir, name)
            if os.path.exists(backup):
                write(path, read(backup))
                say("tile %s: put back as it was" % name)
    for logo, digest in state.get("icons", {}).items():
        path = images_dir + "/" + logo
        if os.path.exists(path) and sha_file(path) == digest:
            os.remove(path)
            changed = True
    shutil.rmtree(state_dir, ignore_errors=True)
    changed = True


if action in ("apply", "reset"):
    apply(action == "reset")
elif action == "remove":
    remove()
else:
    sys.exit("usage: home-groups.py apply|reset|remove ROOT LAYOUT ICONS HAVE LIBRARY")
sys.exit(0 if changed else 3)
