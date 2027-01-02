"""Checks the app's privacy policy (site/site/app/privacy/, docs/app-page.md). tests/website.py checks the app's own page."""

import re
import unittest
from html.parser import HTMLParser
from pathlib import Path

PAGE = (Path(__file__).resolve().parent.parent / "site/site/app/privacy/index.html").read_text(encoding="utf-8")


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


class PrivacyPolicy(unittest.TestCase):
    def setUp(self):
        self.tags = Tags(PAGE)

    def test_nothing_uses_https_for_the_box(self):
        self.assertNotRegex(PAGE, r"https://(www\.)?(faya\.spot|faya\.local|10\.10\.10\.10|box\.lan)")
        self.assertNotIn("upgrade-insecure-requests", PAGE)

    def test_english_and_french_have_the_same_parts_and_links(self):
        self.assertGreater(len(self.tags.parts["en"]), 40)
        self.assertEqual(self.tags.parts["en"], self.tags.parts["fr"])
        self.assertEqual([re.sub("^/site/app/$", "/site/fr/app/", a) for a in self.tags.links["en"]], self.tags.links["fr"])

    def test_it_is_one_small_file(self):
        self.assertEqual([a for a in self.tags.loads if not a.startswith("data:")], [])
        self.assertNotRegex(PAGE, r"@import|url\(")
        self.assertLess(len(PAGE.encode()), 20000)

    def test_people_can_reach_the_app_page_and_us(self):
        self.assertIn("/site/app/", self.tags.links["en"])
        for lang in ("contact", "contact-fr"):
            part = re.search(r'<section id="%s">.*?</section>' % lang, PAGE, re.S).group(0)
            self.assertRegex(part, r'href="(mailto:|https://)', "the policy needs a way to contact us")


if __name__ == "__main__":
    unittest.main()
