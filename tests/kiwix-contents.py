#!/usr/bin/env python3
"""Tests files/kiwix-contents.js (#63) in a browser, on a small stand-in for Kiwix's reader page and its articles.

    pip install playwright && playwright install chromium
    python3 tests/kiwix-contents.py
"""
import os
import re
import sys

from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = open(os.path.join(HERE, "..", "files", "kiwix-contents.js"), encoding="utf-8").read()
SITE = "http://box.test"
READER = """<!DOCTYPE html><html><head><title>ZIM Viewer</title>
<style>html { height: 100% } html, body, #content_iframe { display: flex; flex-direction: column; flex: 1; margin: 0 }</style>
<script src="/kiwix-contents.js" defer></script></head>
<body><div style="height: 40px">Kiwix's bar</div>
<iframe id="content_iframe" width="100%" style="border: 0" src="/content/ARTICLE"></iframe></body></html>"""


def section(level, name, inside=""):
    ident = name.replace(" ", "_")
    return ('<section data-mw-section-id="1"><div class="mw-heading mw-heading%d"><h%d id="%s">%s</h%d></div>'
            '<p style="height: 700px">About %s.</p>%s</section>' % (level, level, ident, name, level, name.lower(), inside))


def wiki(inside, lang="en"):
    return ('<!DOCTYPE html><html><head><meta charset="utf-8"><title>Cat</title></head><body class="mediawiki">'
            '<h1 id="firstHeading">Cat</h1><div id="mw-content-text"><div lang="%s"><p>A cat. '
            '<a id="to-note" href="#note-1">[1]</a></p>%s</div></div></body></html>' % (lang, inside))


NOTE = '<ol><li id="note-1">The note.</li></ol>'
FULL = section(2, "Food", section(3, "Wild food")) + section(2, "Health & care") + section(2, "Notes", NOTE)
# Without sections around them, as in Wiktionary
FLAT = "".join('<div class="mw-heading mw-heading%d"><h%d id="%s">%s</h%d></div><p>Words</p>' % (n, n, t, t, n)
               for n, t in ((2, "English"), (3, "Noun"), (3, "Verb")))
FLAT_LONG = FLAT + "".join('<div class="mw-heading mw-heading2"><h2 id="%s">%s</h2></div>words<p>More</p>' % (t, t)
                           for t in ("French", "Krio"))
PAGES = {
    "full": wiki(FULL),
    "french": wiki(FULL, "fr"),
    "short": wiki(section(2, "One") + section(2, "Two")),
    "flat": wiki(FLAT),
    "flat-long": wiki(FLAT_LONG),
    "already-folds": wiki("".join("<details><summary><h2 id='%s'>%s</h2></summary>Words</details>" % (t, t) for t in "ABCD")),
    "not-a-wiki": "<!DOCTYPE html><body><h2 id=a>A</h2><h2 id=b>B</h2><h2 id=c>C</h2><h2 id=d>D</h2></body>",
}
failed = []


def check(name, right, seen=""):
    print(("ok    " if right else "WRONG ") + name + ("" if right else ": %r" % (seen,)))
    if not right:
        failed.append(name)


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch()
        errors = []

        def answer(route):
            path = route.request.url[len(SITE):].split("#")[0]
            if path == "/kiwix-contents.js":
                route.fulfill(content_type="application/javascript", body=SCRIPT)
            elif path.startswith("/reader/"):
                route.fulfill(content_type="text/html", body=READER.replace("ARTICLE", path[8:]))
            elif path[9:] in PAGES:
                route.fulfill(content_type="text/html", body=PAGES[path[9:]])
            else:
                route.fulfill(status=404, body="")

        def reader(article, width, height=800):
            page = browser.new_page(viewport={"width": width, "height": height})
            page.on("pageerror", lambda e: errors.append(str(e)))
            page.on("console", lambda m: errors.append(m.text) if m.type == "error" and "404" not in m.text else None)
            page.route(SITE + "/**", answer)
            page.goto(SITE + "/reader/" + article)
            page.wait_for_timeout(400)
            return page, page.query_selector("#content_iframe").content_frame()

        # Wide: the list
        page, article = reader("full", 1366)
        names = page.locator("#faya-contents a").all_inner_texts()
        check("the list, smaller sections too", names == ["(Top)", "Food", "Wild food", "Health & care", "Notes"], names)
        check("nothing folds on a wide screen", article.locator(".faya-fold").count() == 0)
        page.get_by_role("link", name="Health & care").click()
        page.wait_for_timeout(200)
        top = article.evaluate("document.getElementById('Health_&_care').getBoundingClientRect().top")
        check("a link goes to its section", abs(top) < 5, top)
        check("and is marked", page.locator("#faya-contents [aria-current]").all_inner_texts() == ["Health & care"])
        page.get_by_role("button", name="Sections in Food").click()
        check("a main section's own list closes", not page.get_by_role("link", name="Wild food").is_visible())
        page.get_by_role("link", name="Notes").press("Enter")
        check("the keyboard moves into the article", article.evaluate("document.activeElement.id") == "Notes")
        page.evaluate("document.getElementById('content_iframe').src = '/content/short'")
        page.wait_for_timeout(500)
        check("no list for a short article", page.locator("#faya-contents").count() == 0)
        width = page.evaluate("document.getElementById('content_iframe').getBoundingClientRect().width")
        check("and it has the whole width again", width == 1366, width)

        # Narrow: folded sections
        page, article = reader("full", 390)
        shut = article.locator(".faya-fold[hidden]")
        check("sections start folded", shut.count() == 3 and page.locator("#faya-contents").count() == 0, shut.count())
        check("without their text", not article.get_by_text("About food.").is_visible())
        food = article.get_by_role("button", name="Food")
        food.click()
        check("a tap opens one", article.get_by_text("About food.").is_visible() and food.get_attribute("aria-expanded") == "true")
        check("with its smaller sections", article.get_by_text("About wild food.").is_visible())
        food.press("Enter")
        check("the keyboard closes it", food.get_attribute("aria-expanded") == "false")
        article.locator("#to-note").click()
        check("a link to a note opens its section", article.get_by_text("The note.").is_visible() and shut.count() == 2)
        article.get_by_role("button", name="Open all sections").click()
        check("open all", shut.count() == 0)
        article.get_by_role("button", name="Close all sections").click()
        check("close all", shut.count() == 3)
        article.evaluate("window.dispatchEvent(new Event('beforeprint'))")
        check("everything is open on paper", shut.count() == 0)
        article.evaluate("window.dispatchEvent(new Event('afterprint'))")
        check("and folded again after", shut.count() == 3)
        page.set_viewport_size({"width": 1366, "height": 800})
        page.wait_for_timeout(200)
        check("a wider window opens them, with the list", shut.count() == 0 and page.locator("#faya-contents").count() == 1)
        check("and headings aren't buttons there", article.locator("h2 [role=button]").count() == 0)

        page, article = reader("flat-long", 390)
        article.get_by_role("button", name="French").click()
        body = article.locator("#mw-content-text").inner_text()
        check("folding without sections around them", article.locator(".faya-fold[hidden]").count() == 2 and "More" in body, body)
        page, article = reader("flat", 390)
        check("few main sections: nothing folds", article.locator(".faya-fold").count() == 0)
        page, article = reader("already-folds", 390)
        check("pages that fold their own are left alone", article.locator(".faya-fold").count() == 0)
        page, article = reader("not-a-wiki", 390)
        check("other sites are left alone on phones", article.locator(".faya-fold").count() == 0)
        page, article = reader("not-a-wiki", 1366)
        check("and on wide screens", page.locator("#faya-contents").count() == 0)
        page, article = reader("french", 1366)
        check("French", re.match("Sommaire", page.locator("#faya-contents").inner_text()) is not None)
        check("no errors", not errors, errors)
        browser.close()
    if failed:
        sys.exit("%d wrong" % len(failed))


if __name__ == "__main__":
    main()
