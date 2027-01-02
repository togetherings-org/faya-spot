#!/usr/bin/env python3
"""Builds what's published at faya.spot, on the internet: the connection page and the website (docs/help-page.md, docs/website.md).

    python3 tools/build-site.py -o _site

- site/ is copied as it is. Its index.html, the connection page, also answers /home/ and every address that has no page (404.html).
- website/ becomes the pages under /site: website/site.json has the pages and the words they share, and website/pages/<language>/
  has each one's own words. English is at /site/..., and French at /site/fr/....
- site/shared.json has the menu, the footer, and the styles for the plans page, /site/plans, which togetherings-org/plans builds.
- Visits to the website are counted with GoatCounter when there's a code (--goatcounter, or GOATCOUNTER_CODE). The connection page and
  the app's privacy policy aren't counted.

Standard library only.
"""

import argparse
import html
import json
import os
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LANGUAGES = ("en", "fr")
# Links to a box, and to the connection page, are always http (docs/help-page.md).
CONNECT = "http://faya.spot/#"

# The menu folds behind a button on small screens, and its drop-downs close when something else is pressed. Without JavaScript the
# links are always shown, and the drop-downs still open and close.
MENU_SCRIPT = """<script>
(function () {
  var menu = document.querySelector(".menu"), button = menu.querySelector("button");
  var drops = Array.prototype.slice.call(menu.querySelectorAll(".drop"));
  function shut(but) { drops.forEach(function (d) { if (d !== but) d.open = false; }); }
  function set(open) {
    menu.className = "menu folds" + (open ? " open" : "");
    button.setAttribute("aria-expanded", String(open));
    button.textContent = button.getAttribute(open ? "data-close" : "data-open");
  }
  set(false);
  button.addEventListener("click", function () { set(!/open/.test(menu.className)); }, false);
  // Before the browser opens a drop-down, so there is never more than one open.
  document.addEventListener("click", function (e) { shut(drops.filter(function (d) { return d.contains(e.target); })[0]); }, false);
  menu.addEventListener("keydown", function (e) {
    if (e.key !== "Escape" && e.key !== "Esc") return;
    var open = drops.filter(function (d) { return d.open; })[0];
    if (open) { shut(); open.querySelector("summary").focus(); }
    else if (/open/.test(menu.className)) { set(false); button.focus(); }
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
<link rel="stylesheet" href="/site/site.css">
"""

# The same GoatCounter account as faya.games and the games, so each of these pages has the website's name in front there.
TRACKER = """<!-- Visits are counted with GoatCounter (no cookies). -->
<script>window.goatcounter = {path: function (p) { return "/faya.spot" + p; }};</script>
<script data-goatcounter="https://%s.goatcounter.com/count" async src="https://gc.zgo.at/count.js"></script>
"""

# Shows this page's views in the footer, from GoatCounter's public counter. The line stays hidden if that can't be read (no script, an
# ad blocker, or a page with no views yet).
# GoatCounter keeps each answer for four hours, and that includes the 0 a new page gets on its first visit. So after a 0 it asks once
# more, with a start date from before the websites: that's a new question, and by then this visit has been counted.
VIEWS_SCRIPT = """<script>
(function () {
  var box = document.getElementById("gc-views"), tries = 0;
  function show(since) {
    var gc = window.goatcounter, tag = document.querySelector("script[data-goatcounter]");
    if (!gc || !gc.get_data) { if (++tries < 50) setTimeout(function () { show(since); }, 200); return; }
    var base = tag.getAttribute("data-goatcounter").replace(/count$/, ""), path = gc.get_data().p, x = new XMLHttpRequest();
    x.open("GET", base + "counter/" + encodeURIComponent(path) + ".json" + (since || ""));
    x.onload = function () {
      var n;
      try { n = String(JSON.parse(x.responseText).count).replace(/[^0-9]/g, ""); } catch (e) { return; }
      if (x.status !== 200 || !Number(n)) { if (n && !since) setTimeout(function () { show("?start=2026-01-01"); }, 15000); return; }
      box.querySelector(".gc-views-n").textContent = Number(n).toLocaleString(document.documentElement.lang);
      box.querySelector("a").href = base + "?filter=" + encodeURIComponent("at:start at:end in:path " + path);
      box.style.display = "";
    };
    x.send();
  }
  show();
})();
</script>
"""

GLOBE = ('<svg viewBox="0 0 20 20" aria-hidden="true" focusable="false"><g fill="none" stroke="currentColor" stroke-width="1.6">'
         '<circle cx="10" cy="10" r="8"/><ellipse cx="10" cy="10" rx="3.6" ry="8"/><path d="M2 10h16"/></g></svg>')

PAGE = """<!DOCTYPE html>
<html lang="{lang}"{colors}>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<meta name="description" content="{about}">
<link rel="canonical" href="{url}">
{alternates}
<meta name="theme-color" content="{theme}">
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
    def __init__(self, folder, goatcounter=None):
        self.folder, self.goatcounter = folder, goatcounter
        self.head = HEAD + (TRACKER % goatcounter if goatcounter else "")
        self.config = json.loads((folder / "site.json").read_text(encoding="utf-8"))
        self.pages = self.config["pages"]

    def menu(self, current, lang):
        """The menu. current: a page's id, "" for the main page, or "plans" (in English only)."""
        words = self.config["words"][lang]
        links = [(address("", lang), words["menu_home"], "")]
        pages = [(address(p["id"], lang), p["menu"][lang], p["id"], p.get("last", False)) for p in self.pages if "menu" in p]
        links += [p[:3] for p in pages if not p[3]] + [("/site/plans/", words["menu_plans"], "plans")] + [p[:3] for p in pages if p[3]]
        rows = ['<li><a href="%s"%s%s>%s</a></li>' % (
            a, ' aria-current="page"' if key == current else "", ' hreflang="en"' if key == "plans" and lang != "en" else "", esc(name))
            for a, name, key in links]
        rows.append(self.drop_downs(current, lang))
        return THEME_SCRIPT + (
            '<nav class="menu" aria-label="{menu}"><div class="wrap">\n'
            '<a class="home" href="{home}"><img src="/site/icons/faya-mascot.svg" alt="" width="36" height="36">Faya Spot</a>\n'
            '<button type="button" aria-expanded="false" aria-controls="menu-links" data-open="{menu}" data-close="{close}">{menu}</button>\n'
            '<ul id="menu-links">\n{rows}\n</ul>\n</div></nav>\n').format(
                menu=esc(words["menu"]), close=esc(words["menu_close"]), home=address("", lang), rows="\n".join(rows)) + MENU_SCRIPT

    def drop_downs(self, current, lang):
        """The end of the menu: our websites (site.json's sites, in order), and the languages (the plans page only has one). faya.games and
        togetherings.org have the same ones: change them together."""
        words = self.config["words"]
        out = '<details class="drop"><summary>%s</summary><div class="panel">\n%s\n</div></details>' % (
            esc(words[lang]["sites"]), "\n".join(
                '<a href="%s"%s><img src="/site/icons/%s" alt="" width="42" height="42"><span><b>%s</b><small>%s</small></span></a>' % (
                    esc(s[lang]), ' aria-current="true"' if s["name"] == "Faya Spot" else "", s["icon"], esc(s["name"]), esc(s["about"][lang]))
                for s in self.config["sites"]))
        if current != "plans":
            out += '\n<details class="drop languages"><summary>%s%s</summary><div class="panel">\n%s\n</div></details>' % (
                GLOBE, esc(words[lang]["language_name"]), "\n".join('<a href="%s" hreflang="%s" lang="%s"%s>%s</a>' % (
                    address(current, l), l, l, ' aria-current="true"' if l == lang else "", esc(words[l]["language_name"]))
                    for l in LANGUAGES))
        return '<li class="drops">%s</li>' % out

    def footer(self, lang):
        words = self.config["words"][lang]
        themes = "".join('<option value="%s">%s</option>' % (t, esc(words["theme_" + t])) for t in ("auto", "light", "dark"))
        made_by = esc(words["made_by"]).format(maker='<a href="https://togetherings.org/%s">Togetherings</a>' % ("" if lang == "en" else lang + "/"),
                                               iiab='<a href="https://internet-in-a-box.org/">Internet-in-a-Box</a>')
        views = ""
        if self.goatcounter:
            views = ('<p id="gc-views" style="display:none">%s <span class="gc-views-n"></span> &middot; '
                     '<a href="https://%s.goatcounter.com/">%s</a></p>\n' % (
                         esc(words["views_for_page"]).replace(" :", "&nbsp;:"), self.goatcounter, esc(words["stats_by"])))
        return ('<footer class="foot"><div class="wrap">\n'
                '<p class="theme" hidden><label for="theme">%s</label> <select id="theme" autocomplete="off">%s</select></p>\n'
                '%s'
                '<p>%s · <a href="%sfaya-spot">%s</a> · <a href="%s">%s</a></p>\n</div></footer>\n'
                '<script>\ndocument.querySelector(".theme").hidden = false;\nfayaTheme(document.getElementById("theme"));\n</script>\n%s') % (
                    esc(words["theme"]), themes, views, made_by,
                    self.config["github"], esc(words["source"]), esc(self.config["feedback"]), esc(words["feedback"]),
                    VIEWS_SCRIPT if views else "")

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

    def whole(self, page, lang, title, about, header, main, colors=None):
        words = self.config["words"][lang]
        url = lambda l: self.config["url"] + address(page, l)[len("/site/"):]
        return PAGE.format(
            lang=lang, title=esc(title), about=esc(about), url=url(lang), head=self.head,
            colors=' class="%s"' % colors if colors else "", theme=self.head_color(colors), skip=esc(words["skip"]),
            alternates="\n".join('<link rel="alternate" hreflang="%s" href="%s">' % (l, url(l)) for l in LANGUAGES),
            menu=self.menu(page, lang), header=header, main=main, footer=self.footer(lang))

    def head_color(self, colors):
        """The color of a page's header in site.css, for the phone's own bar above it."""
        css = (self.folder / "site.css").read_text(encoding="utf-8")
        return re.search(r"^%s \{[^}]*--head: (#\w+)" % re.escape("." + colors if colors else ":root"), css, re.M).group(1)

    def main_page(self, lang):
        words = self.config["words"][lang]
        header = ('<header class="hero"><div class="wrap"><div>\n'
                  '<div class="name"><img src="/site/icons/faya-mascot.svg" alt="" width="88" height="88"><h1>%s</h1></div>\n'
                  '<p class="big">%s</p>\n<p>%s</p>\n'
                  '<p class="links"><a class="button" href="%s#set-up">%s</a></p>\n</div>\n'
                  '<div class="side"><a class="button quiet connect" href="%s%s">%s</a>\n%s</div></div></header>' % (
                      esc(words["title"]), esc(words["big"]), esc(words["intro"]), address("guide", lang),
                      esc(words["set_up"]), CONNECT, lang, esc(words["connect"]),
                      self.text("stack", lang)))
        main = self.text("home", lang, cards_box=self.cards("box", lang), cards_server=self.cards("server", lang))
        return self.whole("", lang, "Faya Spot: %s" % words["big"].rstrip("."), words["intro"], header, main)

    def page(self, page, lang):
        words, name = self.config["words"][lang], page["name"][lang]
        project = "group" in page and page["id"] != "app"
        crumb = '<p class="crumb"><a href="%s">Faya Spot</a> / %s</p>\n' % (address("", lang), esc(words["crumb"])) if project and "menu" not in page else ""
        header = ('<header class="top"><div class="wrap">\n%s<div class="title"><img src="/site/icons/%s" alt="" width="88" height="88">'
                  '<h1>%s</h1></div>\n<p class="intro">%s</p>\n</div></header>' % (crumb, page["icon"], esc(name), esc(page["line"][lang])))
        main = '<div class="body"><div>\n%s</div>\n%s</div>\n' % (self.text(page["id"], lang), self.beside(page, lang, project))
        title = name if "Faya Spot" in name else "%s, Faya Spot" % name
        return self.whole(page["id"], lang, title, page["line"][lang], header, main, page.get("colors"))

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
        elif page["id"] == "guide":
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
        return {"plans": {"head": self.head, "menu": self.menu("plans", "en"), "footer": self.footer("en")}}


def build(out, root=ROOT, goatcounter=None):
    site = Site(root / "website", goatcounter)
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
    parser.add_argument("--goatcounter", default=os.environ.get("GOATCOUNTER_CODE") or None,
                        help="count visits with this GoatCounter code (or set GOATCOUNTER_CODE)")
    args = parser.parse_args()
    out = Path(args.out)
    if args.goatcounter and not re.match(r"[a-z0-9][a-z0-9-]+$", args.goatcounter):
        parser.error("a GoatCounter code is the part before .goatcounter.com, like 'togetherings'")
    if out.exists() and not (out / "here.txt").is_file():
        parser.error("%s has something else in it" % out)
    print("Wrote %s: %d pages under /site" % (out, len(build(out, goatcounter=args.goatcounter))))


if __name__ == "__main__":
    main()
