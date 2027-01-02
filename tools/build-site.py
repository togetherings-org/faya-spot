#!/usr/bin/env python3
"""Builds what's published at faya.spot, on the internet: the connection page and the website (docs/help-page.md, docs/website.md).

    python3 tools/build-site.py -o _site

- site/ is copied as it is. Its index.html, the connection page, also answers /home/ and every address that has no page (404.html).
- website/ becomes the pages under /site: website/site.json has the pages and the words they share, and website/pages/<language>/
  has each one's own words. English is at /site/..., and French at /site/fr/....
- site/shared.json has the menu, the footer, and the styles for the plans page, /site/plans, which togetherings-org/plans builds.

Standard library only.
"""

import argparse
import html
import json
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LANGUAGES = ("en", "fr")
# Links to a box, and to the connection page, are always http (docs/help-page.md).
CONNECT = "http://faya.spot/#"

# The menu folds behind a button on small screens. Without JavaScript the links are always shown.
MENU_SCRIPT = """<script>
(function () {
  var menu = document.querySelector(".menu"), button = menu.querySelector("button");
  function set(open) {
    menu.className = "menu folds" + (open ? " open" : "");
    button.setAttribute("aria-expanded", String(open));
    button.textContent = button.getAttribute(open ? "data-close" : "data-open");
  }
  set(false);
  button.addEventListener("click", function () { set(!/open/.test(menu.className)); }, false);
  menu.addEventListener("keydown", function (e) {
    if ((e.key === "Escape" || e.key === "Esc") && /open/.test(menu.className)) { set(false); button.focus(); }
  }, false);
})();
</script>
"""

# The same theme chooser as faya.games: auto (the device's, as without JavaScript), light, or dark, kept in this browser. It turns
# the stylesheets' dark rules on or off. It comes first in the body, so a page never flashes the other theme.
THEME_SCRIPT = """<script>
(function () {
  var KEY = "faya-theme", dark = [];
  function each(list, use) { Array.prototype.forEach.call(list || [], use); }
  each(document.styleSheets, function (sheet) {
    try {
      each(sheet.cssRules, function (rule) {
        if (rule.media && /prefers-color-scheme: *dark/.test(rule.media.mediaText)) dark.push([rule, rule.media.mediaText]);
      });
    } catch (e) { /* a stylesheet that can't be read keeps the device's theme */ }
  });
  function saved() {
    try { return localStorage.getItem(KEY) || "auto"; } catch (e) { return "auto"; }
  }
  function show(theme) {
    dark.forEach(function (d) { d[0].media.mediaText = theme === "dark" ? "all" : theme === "light" ? "not all" : d[1]; });
  }
  show(saved());
  window.fayaTheme = function (select) {
    function update() { select.value = saved(); if (!select.value) select.value = "auto"; show(select.value); }
    update();
    select.addEventListener("change", function () {
      show(select.value);
      try {
        if (select.value === "auto") localStorage.removeItem(KEY); else localStorage.setItem(KEY, select.value);
      } catch (e) { /* not kept, but this page still changes */ }
    }, false);
    window.addEventListener("storage", update, false);
    window.addEventListener("pageshow", function (e) { if (e.persisted) update(); }, false);
  };
})();
</script>
"""

HEAD = """<link rel="icon" href="/site/icons/faya-mascot.svg" type="image/svg+xml">
<meta name="theme-color" content="#ffb020">
<link rel="stylesheet" href="/site/site.css">
"""

PAGE = """<!DOCTYPE html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<meta name="description" content="{about}">
<link rel="canonical" href="{url}">
{alternates}
{head}</head>
<body>
<a class="skip" href="#main">{skip}</a>
{menu}{header}
<main id="main" class="wrap words">
{main}</main>
{footer}</body>
</html>
"""


def esc(text):
    return html.escape(text, quote=True)


def address(page, lang):
    """Where a page is: /site/collections/ or /site/fr/collections/. The main page has no name."""
    return "/site/" + ("" if lang == "en" else lang + "/") + (page + "/" if page else "")


class Site:
    def __init__(self, folder):
        self.folder = folder
        self.config = json.loads((folder / "site.json").read_text(encoding="utf-8"))
        self.pages = self.config["pages"]

    def menu(self, current, lang):
        """The menu. current: a page's id, "" for the main page, or "plans" (in English only)."""
        words = self.config["words"][lang]
        links = [(address("", lang), words["menu_home"], "")]
        links += [(address(p["id"], lang), p["menu"][lang], p["id"]) for p in self.pages if "menu" in p]
        rows = ['<li><a href="%s"%s>%s</a></li>' % (a, ' aria-current="page"' if key == current else "", esc(name))
                for a, name, key in links]
        rows.append('<li><a href="/site/plans/"%s%s>%s</a></li>' % (
            ' aria-current="page"' if current == "plans" else "", "" if lang == "en" else ' hreflang="en"', esc(words["menu_plans"])))
        rows.append('<li class="connect"><a href="%s%s">%s</a></li>' % (CONNECT, lang, esc(words["connect"])))
        if current != "plans":
            rows += ['<li class="language"><a href="%s" hreflang="%s" lang="%s">%s</a></li>' % (
                address(current, other), other, other, esc(self.config["words"][other]["language_name"]))
                for other in LANGUAGES if other != lang]
        return THEME_SCRIPT + (
            '<nav class="menu" aria-label="{menu}"><div class="wrap">\n'
            '<a class="home" href="{home}"><img src="/site/icons/faya-mascot.svg" alt="" width="36" height="36">Faya Spot</a>\n'
            '<button type="button" aria-expanded="false" aria-controls="menu-links" data-open="{menu}" data-close="{close}">{menu}</button>\n'
            '<ul id="menu-links">\n{rows}\n</ul>\n</div></nav>\n').format(
                menu=esc(words["menu"]), close=esc(words["menu_close"]), home=address("", lang), rows="\n".join(rows)) + MENU_SCRIPT

    def footer(self, lang):
        words = self.config["words"][lang]
        themes = "".join('<option value="%s">%s</option>' % (t, esc(words["theme_" + t])) for t in ("auto", "light", "dark"))
        made_by = esc(words["made_by"]).format(maker='<a href="https://togetherings.org/">Togetherings</a>',
                                               iiab='<a href="https://internet-in-a-box.org/">Internet-in-a-Box</a>')
        # The same row is in faya.games' footer, in the same order (hub.json in its repository).
        sites = " ".join("<b>%s</b>" % esc(s["name"]) if s["name"] == "Faya Spot" else '<a href="%s">%s</a>' % (esc(s[lang]), esc(s["name"]))
                         for s in self.config["sites"])
        return ('<footer class="foot"><div class="wrap">\n'
                '<p class="theme" hidden><label for="theme">%s</label> <select id="theme" autocomplete="off">%s</select></p>\n'
                '<p class="sites">%s: %s</p>\n'
                '<p>%s · <a href="%sfaya-spot">%s</a> · <a href="%s">%s</a></p>\n</div></footer>\n'
                '<script>\ndocument.querySelector(".theme").hidden = false;\nfayaTheme(document.getElementById("theme"));\n</script>\n') % (
                    esc(words["theme"]), themes, esc(words["sites"]) + ("&nbsp;" if lang == "fr" else ""), sites, made_by,
                    self.config["github"], esc(words["source"]), esc(self.config["feedback"]), esc(words["feedback"]))

    def text(self, name, lang, **values):
        """A page's own words, with {cards_box} and the like filled in."""
        text = (self.folder / "pages" / lang / (name + ".html")).read_text(encoding="utf-8")
        return re.sub(r"\{(\w+)\}", lambda m: values[m.group(1)], text)

    def cards(self, group, lang):
        pages = [p for p in self.pages if p.get("group") == group]
        rows = "\n".join(
            '<li class="card"><div><img src="/site/icons/%s" alt="" width="52" height="52"><h3><a href="%s">%s</a></h3></div><p>%s</p></li>'
            % (p["icon"], address(p["id"], lang), esc(p["name"][lang]), esc(p["card"][lang])) for p in pages)
        return '<ul class="cards%s">\n%s\n</ul>' % (" three" if len(pages) == 3 else "", rows)

    def whole(self, page, lang, title, about, header, main):
        words = self.config["words"][lang]
        url = lambda l: self.config["url"] + address(page, l)[len("/site/"):]
        return PAGE.format(
            lang=lang, title=esc(title), about=esc(about), url=url(lang), head=HEAD, skip=esc(words["skip"]),
            alternates="\n".join('<link rel="alternate" hreflang="%s" href="%s">' % (l, url(l)) for l in LANGUAGES),
            menu=self.menu(page, lang), header=header, main=main, footer=self.footer(lang))

    def main_page(self, lang):
        words = self.config["words"][lang]
        header = ('<header class="hero"><div class="wrap"><div>\n'
                  '<div class="name"><img src="/site/icons/faya-mascot.svg" alt="" width="88" height="88"><h1>%s</h1></div>\n'
                  '<p class="big">%s</p>\n<p>%s</p>\n'
                  '<p class="links"><a class="button" href="%s">%s</a> <a class="button quiet" href="%s%s">%s</a></p>\n</div>\n%s</div></header>' % (
                      esc(words["title"]), esc(words["big"]), esc(words["intro"]), address("setup", lang),
                      esc(next(p for p in self.pages if p["id"] == "setup")["name"][lang]), CONNECT, lang, esc(words["connect"]),
                      self.text("stack", lang)))
        main = self.text("home", lang, cards_box=self.cards("box", lang), cards_server=self.cards("server", lang))
        return self.whole("", lang, "Faya Spot: %s" % words["big"].rstrip("."), words["intro"], header, main)

    def page(self, page, lang):
        words, name = self.config["words"][lang], page["name"][lang]
        project = "group" in page and "menu" not in page
        crumb = '<p class="crumb"><a href="%s">Faya Spot</a> / %s</p>\n' % (address("", lang), esc(words["crumb"])) if project else ""
        header = ('<header class="top"><div class="wrap">\n%s<div class="title"><img src="/site/icons/%s" alt="" width="88" height="88">'
                  '<h1>%s</h1></div>\n<p class="intro">%s</p>\n</div></header>' % (crumb, page["icon"], esc(name), esc(page["line"][lang])))
        main = '<div class="body"><div>\n%s</div>\n%s</div>\n' % (self.text(page["id"], lang), self.beside(page, lang, project))
        title = name if "Faya Spot" in name else "%s, Faya Spot" % name
        return self.whole(page["id"], lang, title, page["line"][lang], header, main)

    def beside(self, page, lang, project):
        """The box beside a page's words: how to get it, and its code."""
        words = self.config["words"][lang]
        if "repo" not in page:
            return ""
        heading, lines, link = "get", [], "github"
        if project:
            lines.append(esc(words["works_" + page["group"]]))
            if "root" in page:
                lines.append("%s <b>%s</b>%s" % (esc(words["on_a_box"]), page["root"], "."))
        elif page["id"] == "setup":
            heading, link = "for_now", "steps"
        else:
            heading = "code"
            lines.append(esc(words["code_about"]))
        return ('<aside><div class="box"><h2>%s</h2>\n%s<p class="links"><a class="button" href="%s%s">%s</a></p>\n'
                '<p><a href="/site/plans/#%s"%s>%s</a></p></div></aside>\n' % (
                    esc(words[heading]), "".join("<p>%s</p>\n" % l for l in lines), self.config["github"], page["repo"], esc(words[link]),
                    page["repo"], "" if lang == "en" else ' hreflang="en"', esc(words["whats_next"])))

    def shared(self):
        """What the plans page takes from here (tools/build_roadmap.py in togetherings-org/plans)."""
        return {"plans": {"head": HEAD, "menu": self.menu("plans", "en"), "footer": self.footer("en")}}


def build(out, root=ROOT):
    site = Site(root / "website")
    if out.exists():
        shutil.rmtree(str(out))
    shutil.copytree(str(root / "site"), str(out))
    # The connection page answers every address that has no page of its own, and the box's home page.
    (out / "home").mkdir()
    for name in ("home/index.html", "404.html"):
        shutil.copy(str(root / "site" / "index.html"), str(out / name))
    shutil.copytree(str(root / "website" / "icons"), str(out / "site" / "icons"))
    shutil.copy(str(root / "website" / "site.css"), str(out / "site" / "site.css"))
    pages = {address("", lang): site.main_page(lang) for lang in LANGUAGES}
    pages.update((address(p["id"], lang), site.page(p, lang)) for p in site.pages for lang in LANGUAGES)
    for path, page in pages.items():
        folder = out / path.strip("/")
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "index.html").write_text(page, encoding="utf-8")
    (out / "site" / "shared.json").write_text(json.dumps(site.shared(), ensure_ascii=False, indent=1), encoding="utf-8")
    return sorted(pages)


def main():
    parser = argparse.ArgumentParser(description="Builds what's published at faya.spot.")
    parser.add_argument("-o", "--out", default="_site", help="where to write it (default _site). Anything there is replaced")
    out = Path(parser.parse_args().out)
    if out.exists() and not (out / "here.txt").is_file():
        parser.error("%s has something else in it" % out)
    print("Wrote %s: %d pages under /site" % (out, len(build(out))))


if __name__ == "__main__":
    main()
