#!/usr/bin/env python3
"""Tries the connection page and the website in a browser, as if they were at faya.spot, on a phone and on a computer, in light and dark.
Saves a picture of each page in the folder named on the command line.

    pip install playwright && playwright install chromium
    python3 tests/website-browser.py [pictures]
"""
import importlib.util
import json
import mimetypes
import re
import sys
import tempfile
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("build_site", str(ROOT / "tools" / "build-site.py"))
build_site = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build_site)
HERE = "http://faya.spot"
failed = []


def check(name, right, seen=""):
    print(("ok    " if right else "WRONG ") + name + ("" if right else ": %r" % (seen,)))
    if not right:
        failed.append(name)


class Internet:
    """Answers for faya.spot as GitHub Pages does, or as a box does."""

    def __init__(self, out):
        self.out, self.box = out, False

    def __call__(self, route):
        path = re.sub(r"[?#].*", "", route.request.url[len(HERE):])
        if self.box:
            if path == "/home/menu.json":
                return route.fulfill(status=200, body=json.dumps({"menu_items": []}))
            return route.fulfill(status=200, content_type="text/html", body="<title>The box</title>")
        file = self.out / path.strip("/")
        file = file / "index.html" if file.is_dir() else file
        found = file.is_file()
        file = file if found else self.out / "404.html"
        route.fulfill(status=200 if found else 404, body=file.read_bytes(),
                      content_type=(mimetypes.guess_type(str(file))[0] or "text/plain") + "; charset=utf-8")


def links(page):
    """The links at the top of the connection page that show: [(words, address)]."""
    return page.evaluate("""() => [].filter.call(document.querySelectorAll(".abouts a"), a => a.offsetParent)
        .map(a => [a.textContent, a.getAttribute("href")])""")


def connection_page(browser, internet):
    page = browser.new_context(locale="en-US").new_page()
    page.route(HERE + "/**", internet)
    for address, second in (("/", None), ("/home/", None), ("/kolibri/en/learn/", None), ("/nothing-here", None),
                            ("/collections/health", ["About Collections", "/site/collections/"]),
                            ("/downloads", ["About Downloads", "/site/downloads/"]), ("/app", ["About the app", "/site/app/"]),
                            ("/guide", ["About the guide", "/site/guide/"]), ("/bentopdf/", ["About BentoPDF offline", "/site/bentopdf/"])):
        page.goto(HERE + address)
        want = [["About Faya Spot", "/site/"]] + ([second] if second else [])
        check("links at the top of " + address, links(page) == want, links(page))
        check(address + " stays where it is", page.url == HERE + address, page.url)
    page.goto(HERE + "/collections")
    page.click("nav > a:visible")
    want = [["À propos de Faya Spot", "/site/fr/"], ["À propos des collections", "/site/fr/collections/"]]
    check("the links in French", links(page) == want, links(page))
    # The button asks the box for the same address, whole. The time is taken out to compare them.
    for address, want in (("/", "/home/?try="), ("/#fr", "/home/?try="), ("/collections/health", "/collections/health?try="),
                          ("/kolibri/en/learn/#/topics/t/abc", "/kolibri/en/learn/?try=#/topics/t/abc"),
                          ("/kiwix/viewer?books=a&q=b&try=12#c/d", "/kiwix/viewer?books=a&q=b&try=#c/d"),
                          ("/app?try=5", "/app?try="), ("/site/nothing", "/home/?try=")):
        internet.box = False
        page.goto(HERE + address)
        page.wait_for_load_state("networkidle")
        internet.box = True
        page.locator(".go:visible").first.click()
        page.wait_for_function("document.title === 'The box'")
        got = re.sub(r"try=\d+", "try=", page.url[len(HERE):])
        check("the button on " + address, got == want, got)
    # On http, the page finds the box by itself when someone comes back to it, and goes to the same address.
    internet.box = False
    page.goto(HERE + "/downloads#linux")
    page.wait_for_load_state("networkidle")
    internet.box = True
    page.evaluate("window.dispatchEvent(new Event('online'))")
    page.wait_for_function("document.title === 'The box'")
    got = re.sub(r"try=\d+", "try=", page.url[len(HERE):])
    check("it finds the box by itself", got == "/downloads?try=#linux", got)
    internet.box = False
    page.context.close()


def every_page(browser, internet, paths, pictures):
    for size, width, height in (("phone", 360, 740), ("computer", 1280, 800)):
        for theme in ("light", "dark"):
            context = browser.new_context(viewport={"width": width, "height": height}, color_scheme=theme, locale="en-US")
            page = context.new_page()
            errors = []
            page.on("pageerror", lambda e: errors.append(str(e)))
            page.route(HERE + "/**", internet)
            for path in ["/", "/collections"] + paths + ["/site/app/privacy/"]:
                page.goto(HERE + path)
                page.wait_for_load_state("networkidle")
                wide = page.evaluate("document.documentElement.scrollWidth")
                check("%s fits a %s, %s" % (path, size, theme), wide <= width, wide)
                broken = page.evaluate("[].filter.call(document.images, i => !i.naturalWidth).map(i => i.src)")
                check("%s's pictures, %s, %s" % (path, size, theme), not broken, broken)
                if pictures:
                    name = (path.strip("/").replace("/", "-") or "connection") + "-%s-%s.png" % (size, theme)
                    page.screenshot(path=str(pictures / name), full_page=True)
            check("no errors on a %s, %s" % (size, theme), not errors, errors)
            context.close()


def menu_and_theme(browser, internet, pictures):
    context = browser.new_context(viewport={"width": 360, "height": 740}, locale="en-US")
    page = context.new_page()
    page.route(HERE + "/**", internet)
    page.goto(HERE + "/site/")
    check("the menu starts closed on a phone", not page.is_visible("#menu-links"))
    page.click(".menu button")
    check("the menu opens", page.is_visible("#menu-links") and page.get_attribute(".menu button", "aria-expanded") == "true")
    if pictures:
        page.screenshot(path=str(pictures / "menu-open-phone.png"))
    page.click("text=Our websites")
    check("the websites open in the menu", page.is_visible("text=Learning games, lessons, and tools"))
    page.click(".languages summary")
    check("only one drop-down is open", not page.is_visible("text=Learning games, lessons, and tools") and page.is_visible("text=Français"))
    wide = page.evaluate("document.documentElement.scrollWidth")
    check("the open menu fits a phone", wide <= 360, wide)
    if pictures:
        page.screenshot(path=str(pictures / "menu-languages-phone.png"))
    page.keyboard.press("Escape")
    check("Escape closes the drop-down first", page.is_visible("#menu-links") and not page.is_visible("text=Français"))
    page.keyboard.press("Escape")
    check("Escape closes the menu", not page.is_visible("#menu-links"))
    light = page.evaluate("getComputedStyle(document.body).backgroundColor")
    page.select_option("#theme", "dark")
    dark = page.evaluate("getComputedStyle(document.body).backgroundColor")
    check("the theme changes the page", light != dark, (light, dark))
    page.goto(HERE + "/site/fr/collections/")
    check("the theme stays on the next page", page.evaluate("getComputedStyle(document.body).backgroundColor") == dark)
    page.click(".menu button")
    page.click(".languages summary")
    page.click("text=English")
    check("English opens the same page", page.url == HERE + "/site/collections/", page.url)
    context.close()
    # On a computer: the whole menu in one line, from the smallest width it isn't folded at.
    context = browser.new_context(viewport={"width": 1170, "height": 700}, locale="en-US")
    page = context.new_page()
    page.route(HERE + "/**", internet)
    for path in ("/site/", "/site/fr/"):
        page.goto(HERE + path)
        check("the menu of %s is in one line" % path, page.evaluate("document.querySelector('.menu').offsetHeight") < 75,
              page.evaluate("document.querySelector('.menu').offsetHeight"))
    page.click("text=Nos sites")
    check("the websites open", page.is_visible("text=Togetherings >> nth=0"))
    if pictures:
        page.screenshot(path=str(pictures / "websites-computer.png"))
    page.click("h1")
    check("pressing somewhere else closes them", not page.is_visible(".panel >> nth=0"))
    context.close()
    context = browser.new_context(java_script_enabled=False, viewport={"width": 360, "height": 740})
    page = context.new_page()
    page.route(HERE + "/**", internet)
    page.goto(HERE + "/site/")
    check("without JavaScript, the menu shows", page.is_visible("#menu-links"))
    page.click("text=Our websites")
    check("without JavaScript, the websites open", page.is_visible("text=Learning games, lessons, and tools"))
    context.close()


def main():
    pictures = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    if pictures:
        pictures.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder, sync_playwright() as p:
        out = Path(folder) / "site"
        paths = build_site.build(out)
        internet = Internet(out)
        browser = p.chromium.launch()
        connection_page(browser, internet)
        menu_and_theme(browser, internet, pictures)
        every_page(browser, internet, paths, pictures)
        browser.close()
    sys.exit("%d wrong" % len(failed) if failed else 0)


if __name__ == "__main__":
    main()
