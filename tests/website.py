"""Checks the website under /site (website/, tools/build-site.py, docs/website.md), by building it."""

import importlib.util
import json
import re
import tempfile
import unittest
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("build_site", str(ROOT / "tools" / "build-site.py"))
build_site = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build_site)
CONFIG = json.loads((ROOT / "website" / "site.json").read_text(encoding="utf-8"))
# Built by togetherings-org/plans, which the workflow adds after this site's own pages.
PLANS = "/site/plans/"


class Tags(HTMLParser):
    def __init__(self, page):
        super().__init__()
        self.tags, self.links, self.loads, self.ids = [], [], [], []
        self.feed(page)

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        self.tags.append(tag)
        if tag == "a":
            self.links.append(attrs["href"])
        if "id" in attrs:
            self.ids.append(attrs["id"])
        if tag in ("img", "script") and "src" in attrs:
            self.loads.append(attrs["src"])
        if tag == "link" and attrs["rel"] in ("icon", "stylesheet"):
            self.loads.append(attrs["href"])


def colors(css, dark):
    """The colors of the light theme, or of the dark one (which has the light one's where it doesn't say)."""
    blocks = re.findall(r":root \{(.*?)\}", css, re.S)
    found = {}
    for block in blocks[:2 if dark else 1]:
        found.update(re.findall(r"--([\w-]+): (#[0-9a-f]{6})", block))
    return found


def contrast(a, b):
    def light(color):
        parts = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
        parts = [p / 12.92 if p <= .03928 else ((p + .055) / 1.055) ** 2.4 for p in parts]
        return .2126 * parts[0] + .7152 * parts[1] + .0722 * parts[2]
    high, low = sorted((light(a), light(b)), reverse=True)
    return (high + .05) / (low + .05)


class Website(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.folder = tempfile.TemporaryDirectory()
        cls.out = Path(cls.folder.name) / "site"
        cls.paths = build_site.build(cls.out)
        cls.pages = {p: (cls.out / p.strip("/") / "index.html").read_text(encoding="utf-8") for p in cls.paths}

    @classmethod
    def tearDownClass(cls):
        cls.folder.cleanup()

    def each(self):
        for path, page in self.pages.items():
            with self.subTest(path):
                yield path, page, Tags(page)

    def test_every_page_is_there_in_both_languages(self):
        names = [""] + [p["id"] + "/" for p in CONFIG["pages"]]
        self.assertEqual(self.paths, sorted(["/site/" + n for n in names] + ["/site/fr/" + n for n in names]))
        self.assertEqual(sorted(CONFIG["words"]["en"]), sorted(CONFIG["words"]["fr"]))

    def test_the_connection_page_answers_everything_else(self):
        page = (self.out / "index.html").read_bytes()
        for name in ("home/index.html", "404.html"):
            self.assertEqual((self.out / name).read_bytes(), page)
        self.assertFalse((self.out / "app").exists(), "nothing but /site has pages of its own")

    def test_links_to_a_box_are_http(self):
        """A browser that's told to use HTTPS can't open a box (docs/help-page.md)."""
        for _, page, tags in self.each():
            for link in tags.links:
                self.assertNotRegex(link, r"^https://(www\.)?(faya\.spot|faya\.local|10\.10\.10\.10|box\.lan)")
            self.assertNotIn("upgrade-insecure-requests", page)
            self.assertNotIn("serviceWorker", page)

    def test_links_and_files_on_this_site_exist(self):
        for _, _, tags in self.each():
            for link in tags.links + tags.loads:
                if link.startswith("/") and not link.startswith(PLANS):
                    path = self.out / link.split("#")[0].strip("/")
                    self.assertTrue(path.is_file() or (path / "index.html").is_file(), link)
                elif link.startswith("#"):
                    self.assertIn(link[1:], tags.ids)

    def test_nothing_loads_from_other_sites(self):
        for _, page, tags in self.each():
            self.assertEqual([a for a in tags.loads if not a.startswith("/site/")], [])
        css = (self.out / "site" / "site.css").read_text(encoding="utf-8")
        self.assertNotRegex(css, r"@import|url\(")

    def test_english_and_french_have_the_same_parts_and_links(self):
        for path, page in self.pages.items():
            if path.startswith("/site/fr/"):
                continue
            with self.subTest(path):
                english, french = Tags(page), Tags(self.pages[path.replace("/site/", "/site/fr/", 1)])
                self.assertEqual(english.tags, french.tags)

                def same(links):
                    return [re.sub(r"#(en|fr)$", "", re.sub(r"^(/site/|https://faya\.games/)fr/", r"\1", a)) for a in links]
                self.assertEqual(same(english.links), same(french.links))

    def test_every_page_has_the_menu_and_says_where_it_is(self):
        for path, page, tags in self.each():
            for name in ("app", "setup", "guide"):
                self.assertIn(build_site.address(name, "fr" if "/fr/" in path else "en"), tags.links)
            self.assertIn(PLANS, tags.links)
            self.assertEqual(tags.tags.count("h1"), 1)
            menu = any(path.rstrip("/").endswith(n) for n in ("site", "fr", "app", "setup", "guide"))
            self.assertEqual(page.count('aria-current="page"'), 1 if menu else 0)

    def test_what_the_plans_page_takes(self):
        shared = json.loads((self.out / "site" / "shared.json").read_text(encoding="utf-8"))["plans"]
        self.assertEqual(sorted(shared), ["footer", "head", "menu"])
        self.assertIn('<a href="/site/plans/" aria-current="page">', shared["menu"])
        self.assertIn("/site/site.css", shared["head"])

    def test_the_colors_are_easy_to_read(self):
        css = (ROOT / "website" / "site.css").read_text(encoding="utf-8")
        for dark in (False, True):
            c = colors(css, dark)
            for text, behind in (("ink", "bg"), ("ink", "card"), ("ink", "chip"), ("muted", "bg"), ("link", "bg"), ("link", "card"),
                                 ("link", "chip"), ("on-head", "head"), ("on-accent", "accent")):
                with self.subTest(dark=dark, text=text, behind=behind):
                    self.assertGreaterEqual(contrast(c[text], c[behind]), 4.5)

    def test_scripts_work_on_old_phones(self):
        """Plain JavaScript from before 2015."""
        for _, page, _ in self.each():
            for script in re.findall(r"<script>(.*?)</script>", page, re.S):
                self.assertNotRegex(script, r"=>|`|\b(let|const|class|async)\b|classList\.toggle")


if __name__ == "__main__":
    unittest.main()
