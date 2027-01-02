"""Checks the help page (site/index.html, docs/help-page.md)."""

import re
import unittest
from html.parser import HTMLParser
from pathlib import Path

SITE = Path(__file__).resolve().parent.parent / "site"
PAGE = (SITE / "index.html").read_text(encoding="utf-8")


class Tags(HTMLParser):
    """The tags inside each language's parts, and every address the page loads or links to."""

    def __init__(self):
        super().__init__()
        self.lang, self.depth, self.parts, self.links, self.loads = None, 0, {"en": [], "fr": []}, [], []

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == "a":
            self.links.append(attrs.get("href", ""))
        self.loads += [attrs[k] for k in ("src", "srcset", "data") if k in attrs]
        if tag == "link":
            self.loads.append(attrs.get("href", ""))
        if tag == "div" and self.lang is None and attrs.get("lang"):
            self.lang, self.depth = attrs["lang"], 0
        if self.lang:
            self.depth += tag == "div"
            self.parts[self.lang].append(tag)

    def handle_endtag(self, tag):
        if self.lang and tag == "div":
            self.depth -= 1
            if not self.depth:
                self.lang = None


class HelpPage(unittest.TestCase):
    def setUp(self):
        self.tags = Tags()
        self.tags.feed(PAGE)

    def test_nothing_uses_https_for_the_box(self):
        self.assertNotRegex(PAGE, r"https://(www\.)?(faya\.spot|faya\.local|10\.10\.10\.10|box\.lan)")
        self.assertNotIn("upgrade-insecure-requests", PAGE)
        self.assertIn("http://faya.spot/home/", self.tags.links)

    def test_english_and_french_have_the_same_parts(self):
        self.assertGreater(len(self.tags.parts["en"]), 40)
        self.assertEqual(self.tags.parts["en"], self.tags.parts["fr"])

    def test_it_is_one_small_file(self):
        self.assertEqual([a for a in self.tags.loads if not a.startswith("data:")], [])
        self.assertNotRegex(PAGE, r"@import|url\(")
        self.assertLess(len(PAGE.encode()), 20000)

    def test_it_leads_to_the_website(self):
        """From the top of the page, and from the last section, in each language."""
        for address in ("/site/", "/site/fr/"):
            self.assertEqual(self.tags.links.count(address), 2)
        for page in re.findall(r'(\w+):\["', re.search(r"var about=\{.*?\}", PAGE).group(0)):
            self.assertTrue((SITE.parent / "website" / "pages" / "en" / (page + ".html")).is_file(), page)

    def test_the_file_that_says_this_is_the_internet(self):
        self.assertTrue((SITE / "here.txt").is_file())
        self.assertTrue(re.search(r'"/here\.txt"', PAGE))


if __name__ == "__main__":
    unittest.main()
