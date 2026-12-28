"""Checks the app's page and its privacy policy (site/app/, docs/app-page.md)."""

import re
import unittest
from html.parser import HTMLParser
from pathlib import Path

SITE = Path(__file__).resolve().parent.parent / "site"
PAGES = {name: (SITE / name).read_text(encoding="utf-8") for name in ("app/index.html", "app/privacy/index.html")}


class Tags(HTMLParser):
    """The tags and links inside each language's parts, and every address the page loads."""

    def __init__(self, page):
        super().__init__()
        self.lang, self.depth, self.loads = None, 0, []
        self.parts, self.links = {"en": [], "fr": []}, {"en": [], "fr": []}
        self.feed(page)

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        self.loads += [attrs[k] for k in ("src", "srcset", "data") if k in attrs]
        if tag == "link":
            self.loads.append(attrs.get("href", ""))
        if tag == "div" and self.lang is None and attrs.get("lang"):
            self.lang, self.depth = attrs["lang"], 0
        if self.lang:
            self.depth += tag == "div"
            self.parts[self.lang].append(tag)
            if tag == "a":
                self.links[self.lang].append(attrs.get("href", ""))

    def handle_endtag(self, tag):
        if self.lang and tag == "div":
            self.depth -= 1
            if not self.depth:
                self.lang = None


class AppPages(unittest.TestCase):
    def each(self):
        for name, page in PAGES.items():
            with self.subTest(name):
                yield page, Tags(page)

    def test_nothing_uses_https_for_the_box(self):
        for page, _ in self.each():
            self.assertNotRegex(page, r"https://(www\.)?(faya\.spot|faya\.local|10\.10\.10\.10|box\.lan)")
            self.assertNotIn("upgrade-insecure-requests", page)

    def test_english_and_french_have_the_same_parts_and_links(self):
        for _, tags in self.each():
            self.assertGreater(len(tags.parts["en"]), 40)
            self.assertEqual(tags.parts["en"], tags.parts["fr"])
            self.assertEqual([re.sub(r"#en$", "#fr", a) for a in tags.links["en"]], tags.links["fr"])

    def test_each_is_one_small_file(self):
        for page, tags in self.each():
            self.assertEqual([a for a in tags.loads if not a.startswith("data:")], [])
            self.assertNotRegex(page, r"@import|url\(")
            self.assertLess(len(page.encode()), 20000)

    def test_links_on_this_site_have_a_page(self):
        for _, tags in self.each():
            for link in tags.links["en"]:
                if link.startswith("/"):
                    self.assertTrue((SITE / link.split("#")[0].lstrip("/") / "index.html").is_file(), link)

    def test_people_can_reach_the_privacy_policy_and_us(self):
        self.assertIn("/app/privacy/#en", Tags(PAGES["app/index.html"]).links["en"])
        for lang in ("contact", "contact-fr"):
            part = re.search(r'<section id="%s">.*?</section>' % lang, PAGES["app/privacy/index.html"], re.S).group(0)
            self.assertRegex(part, r'href="(mailto:|https://)', "the policy needs a way to contact us")


if __name__ == "__main__":
    unittest.main()
