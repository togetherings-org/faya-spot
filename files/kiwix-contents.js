// faya-spot (github.com/togetherings-org/faya-spot): an article's contents in Kiwix (#63).
// Wikipedia's files for Kiwix leave the contents list to the reader, and the Kiwix server's reader has none.
// nginx adds this script to the reader page only (steps/84-kiwix-contents.sh). Articles open in a frame inside
// it, and this reads that frame, as Kiwix's own script does. The files themselves are never changed.
// - Wide screens: the contents down the left side, beside the frame. It marks the section being read.
// - Phones and narrow windows: the article's main sections start folded, so their headings are the contents.
//   Not on pages with only one or two main sections, such as Wiktionary's, where the main heading is the
//   language: folding those would hide what the person came for.
// Only for pages made by MediaWiki (Wikipedia, Wiktionary, WikiMed, and other wikis), told by how the page is
// made, not by the file's name. Other sites may have a menu of their own, or headings that are only for looks.
(function () {
  "use strict";
  if (window.top !== window.self || window.FayaKiwixContents) return;
  window.FayaKiwixContents = true;
  var WIDE = "(min-width: 1100px)";
  var SIDE = 264; // the list's width, in px
  var FEWEST = 3; // headings (and, for folding, main sections)
  var SHOW_ALL = 28; // with more headings than this, smaller sections show only under the one being read
  var WORDS = {
    en: { contents: "Contents", top: "(Top)", open: "Open all sections", close: "Close all sections", more: "Sections in {name}" },
    fr: { contents: "Sommaire", top: "(Début)", open: "Ouvrir toutes les sections", close: "Fermer toutes les sections",
      more: "Sections de {name}" }
  };
  var frame = document.getElementById("content_iframe");
  if (!frame || !window.matchMedia) return;
  var wide = window.matchMedia(WIDE);
  var nav = null;
  var now = null; // the article in the frame: { doc, win, words, items, folds, all, opened }
  var opened = {}; // the sections people opened, by article, for when they come back to it

  // The list, in the reader page

  var style = document.createElement("style");
  style.textContent = [
    "#faya-contents { position: fixed; left: 0; bottom: 0; width: " + SIDE + "px; box-sizing: border-box; overflow-y: auto;",
    "  overscroll-behavior: contain; padding: 14px 10px 24px 16px; background: #fff; color: #202122;",
    "  border-right: 1px solid #c8ccd1; font: 14px/1.4 system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif; }",
    "#faya-contents[hidden] { display: none; }",
    "#faya-contents h2 { margin: 0 0 6px; padding: 0 0 6px 22px; font-size: 15px; border-bottom: 1px solid #c8ccd1; }",
    "#faya-contents ul { list-style: none; margin: 0; padding: 0; }",
    "#faya-contents ul ul { padding-left: 14px; }",
    "#faya-contents ul ul[hidden] { display: none; }",
    "#faya-contents li { position: relative; }",
    "#faya-contents a { display: block; margin-left: 22px; padding: 4px 4px; color: #3366cc; text-decoration: none;",
    "  overflow-wrap: anywhere; border-radius: 2px; }",
    "#faya-contents a:hover { text-decoration: underline; }",
    "#faya-contents a[aria-current] { color: #202122; font-weight: 700; }",
    "#faya-contents button { all: unset; position: absolute; left: 0; top: 3px; width: 22px; height: 22px; cursor: pointer;",
    "  display: flex; align-items: center; justify-content: center; border-radius: 2px; }",
    "#faya-contents button::before { content: ''; width: 6px; height: 6px; border: solid #54595d; border-width: 0 2px 2px 0;",
    "  transform: rotate(-45deg); }",
    "#faya-contents button[aria-expanded=true]::before { transform: translateY(-2px) rotate(45deg); }",
    "#faya-contents button:hover { background: #eaecf0; }",
    "#faya-contents a:focus-visible, #faya-contents button:focus-visible { outline: 2px solid #3366cc; outline-offset: -1px; }",
    "@media print { #faya-contents { display: none !important; }",
    "  #content_iframe { margin-left: 0 !important; width: 100% !important; } }"
  ].join("\n");
  document.head.appendChild(style);

  // Folding, in the article's page
  var FOLD_STYLE = [
    ".faya-fold-button { display: flex; align-items: center; gap: 10px; cursor: pointer; min-height: 40px; }",
    ".faya-fold-button::before { content: ''; flex: none; width: 8px; height: 8px; margin: 0 2px 0 4px; border: solid currentColor;",
    "  border-width: 0 2px 2px 0; transform: rotate(-45deg); }",
    ".faya-fold-button[aria-expanded=true]::before { transform: translateY(-2px) rotate(45deg); }",
    ".faya-fold-button:focus-visible, .faya-fold-all:focus-visible { outline: 2px solid #3366cc; outline-offset: 2px; }",
    ".faya-folds-on .mw-heading2 { clear: both; }",
    ".faya-fold-all { all: unset; display: block; clear: both; box-sizing: border-box; min-height: 40px; padding: 10px 4px; cursor: pointer;",
    "  color: #3366cc; font: 14px/1.4 system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif; }",
    ".faya-fold-all[hidden] { display: none; }"
  ].join("\n");

  function nameOf(heading) {
    var copy = heading.cloneNode(true);
    var extra = copy.querySelectorAll(".mw-editsection, .reference, style, script");
    for (var i = 0; i < extra.length; i++) extra[i].parentNode.removeChild(extra[i]);
    return copy.textContent.replace(/\s+/g, " ").trim();
  }

  // The article's headings, as main sections with their smaller ones: [{ el, level, name, under: [...] }]
  function headingsOf(doc) {
    var body = doc.getElementById("mw-content-text");
    if (!body || !doc.body.classList.contains("mediawiki")) return [];
    var found = body.querySelectorAll("h2, h3, h4");
    var items = [];
    for (var i = 0; i < found.length; i++) {
      var el = found[i];
      // Real sections only: not boxes with a heading for looks, or MediaWiki's own list.
      if (!el.id || el.closest("table, .toc, #toc, .navbox")) continue;
      if (!el.closest(".mw-heading, section[data-mw-section-id], details") && !el.querySelector(".mw-headline")) continue;
      var name = nameOf(el);
      if (!name) continue;
      var item = { el: el, level: Number(el.tagName.charAt(1)), name: name, under: [] };
      if (item.level === 2 || !items.length) items.push(item);
      else items[items.length - 1].under.push(item);
    }
    return items;
  }

  function flat(items) {
    var all = [];
    items.forEach(function (item) { all.push(item); all.push.apply(all, item.under); });
    return all;
  }

  function idOf(hash) {
    var id = hash.replace(/^#/, "");
    try { return decodeURIComponent(id); } catch (e) { return id; }
  }

  // The wide list

  function removeList() {
    if (nav) { nav.parentNode.removeChild(nav); nav = null; }
    frame.style.marginLeft = "";
    frame.style.width = "";
  }

  function place() {
    // Kiwix's top bar comes and goes as people scroll, and the frame moves with it.
    if (nav) nav.style.top = Math.max(0, Math.round(frame.getBoundingClientRect().top)) + "px";
  }

  function go(item, keyboard) {
    var el = item ? item.el : now.doc.getElementById("firstHeading") || now.doc.body;
    if (item) {
      if (idOf(now.win.location.hash) !== el.id) now.win.location.hash = "#" + encodeURIComponent(el.id);
      el.scrollIntoView();
    } else {
      now.win.scrollTo(0, 0);
    }
    if (keyboard) {
      if (!el.hasAttribute("tabindex")) el.setAttribute("tabindex", "-1");
      el.focus({ preventScroll: true });
    }
    mark();
  }

  function addLink(list, name, item) {
    var li = document.createElement("li");
    var a = document.createElement("a");
    a.textContent = name;
    // The reader's own address for the section, so it can open in a new tab too.
    a.href = window.location.hash.replace(/^(#[^#]*).*$/, "$1") + (item ? "#" + encodeURIComponent(item.el.id) : "");
    a.addEventListener("click", function (event) {
      if (event.ctrlKey || event.metaKey || event.shiftKey) return;
      event.preventDefault();
      go(item, event.detail === 0);
    });
    li.appendChild(a);
    list.appendChild(li);
    return { li: li, a: a };
  }

  function drawList() {
    removeList();
    if (!wide.matches || now.all.length < FEWEST) return;
    nav = document.createElement("nav");
    nav.id = "faya-contents";
    nav.lang = now.lang;
    nav.setAttribute("aria-labelledby", "faya-contents-title");
    var title = document.createElement("h2");
    title.id = "faya-contents-title";
    title.textContent = now.words.contents;
    nav.appendChild(title);
    var list = document.createElement("ul");
    nav.appendChild(list);
    now.topLink = addLink(list, now.words.top, null).a;
    now.items.forEach(function (item) {
      var made = addLink(list, item.name, item);
      item.link = made.a;
      item.list = null;
      if (!item.under.length) return;
      item.list = document.createElement("ul");
      item.under.forEach(function (small) {
        var one = addLink(item.list, small.name, small);
        small.link = one.a;
        if (small.level > 3) one.li.style.paddingLeft = "12px";
      });
      item.button = document.createElement("button");
      item.button.type = "button";
      item.button.setAttribute("aria-label", now.words.more.replace("{name}", item.name));
      item.button.addEventListener("click", function () {
        item.shown = item.list.hidden;
        showUnder(item);
      });
      item.shown = now.all.length <= SHOW_ALL ? true : null; // null: only while it's being read
      made.li.insertBefore(item.button, made.a);
      made.li.appendChild(item.list);
      showUnder(item);
    });
    document.body.insertBefore(nav, frame);
    frame.style.marginLeft = SIDE + "px";
    frame.style.width = "calc(100% - " + SIDE + "px)";
    place();
    now.marked = undefined;
    mark();
  }

  function showUnder(item) {
    if (!item.list) return;
    var show = item.shown === null ? item === now.reading : item.shown;
    item.list.hidden = !show;
    item.button.setAttribute("aria-expanded", show ? "true" : "false");
  }

  // Marks the section being read: the last heading above the upper part of the page.
  function mark() {
    if (!nav || !now) return;
    var line = Math.min(160, now.win.innerHeight / 4);
    var at = null;
    var main = null;
    now.items.forEach(function (item) {
      [item].concat(item.under).forEach(function (one) {
        if (one.el.getClientRects().length && one.el.getBoundingClientRect().top <= line) { at = one; main = item; }
      });
    });
    if (now.marked === at) return;
    if (now.marked !== undefined) (now.marked ? now.marked.link : now.topLink).removeAttribute("aria-current");
    now.marked = at;
    var before = now.reading;
    now.reading = main;
    if (before && before !== main) showUnder(before);
    if (main) showUnder(main);
    var link = at ? at.link : now.topLink;
    link.setAttribute("aria-current", "true");
    // Keep it in sight in a long list, without moving the page.
    var box = nav.getBoundingClientRect();
    var spot = link.getBoundingClientRect();
    if (spot.top < box.top + 40) nav.scrollTop -= box.top + 40 - spot.top;
    else if (spot.bottom > box.bottom - 40) nav.scrollTop += spot.bottom - box.bottom + 40;
  }

  // Folded sections

  // What belongs to a main section: everything after its heading, up to the next main one.
  function makeFold(item) {
    var doc = now.doc;
    var head = item.el.closest(".mw-heading") || item.el;
    var box = doc.createElement("div");
    box.className = "faya-fold";
    box.id = "faya-fold-" + now.folds.length;
    var next = head.nextSibling;
    while (next && !(next.nodeType === 1 && (next.matches("h2, .mw-heading2, section[data-mw-section-id]") &&
        !(next.tagName === "SECTION" && head.parentNode.tagName === "SECTION")))) {
      var after = next.nextSibling;
      box.appendChild(next);
      next = after;
    }
    head.parentNode.insertBefore(box, next);
    var button = doc.createElement("span");
    button.className = "faya-fold-button";
    var words = doc.createElement("span");
    while (item.el.firstChild) words.appendChild(item.el.firstChild);
    button.appendChild(words);
    item.el.appendChild(button);
    var fold = { box: box, button: button, id: item.el.id };
    button.addEventListener("click", function (event) {
      if (!now.folding || event.target.closest("a")) return;
      setFold(fold, box.hasAttribute("hidden"), true);
    });
    button.addEventListener("keydown", function (event) {
      if (!now.folding || event.target !== button || (event.key !== "Enter" && event.key !== " ")) return;
      event.preventDefault();
      setFold(fold, box.hasAttribute("hidden"), true);
    });
    // The browser's Find in page opens a folded section by itself, where it can.
    box.addEventListener("beforematch", function () { setFold(fold, true, true); });
    return fold;
  }

  function setFold(fold, open, remember) {
    if (open) fold.box.removeAttribute("hidden");
    else fold.box.setAttribute("hidden", "until-found");
    fold.button.setAttribute("aria-expanded", open ? "true" : "false");
    if (remember) now.opened[fold.id] = open;
    drawAllButton();
  }

  function drawAllButton() {
    if (!now.allButton) return;
    now.allOpen = now.folds.every(function (fold) { return !fold.box.hasAttribute("hidden"); });
    now.allButton.textContent = now.allOpen ? now.words.close : now.words.open;
  }

  function foldSections() {
    // Files that already fold their sections (details) keep their own way.
    var able = now.items.length >= FEWEST && !now.items.some(function (item) { return item.el.closest("details"); });
    now.folding = able && !wide.matches;
    if (!able || (!now.folding && !now.folds.length)) return;
    var doc = now.doc;
    if (!now.folds.length) {
      var look = doc.createElement("style");
      look.textContent = FOLD_STYLE;
      doc.head.appendChild(look);
      now.items.forEach(function (item) { now.folds.push(makeFold(item)); });
      now.allButton = doc.createElement("button");
      now.allButton.type = "button";
      now.allButton.className = "faya-fold-all";
      now.allButton.lang = now.lang;
      now.allButton.addEventListener("click", function () {
        var open = !now.allOpen;
        now.folds.forEach(function (fold) { setFold(fold, open, true); });
      });
      var first = now.items[0].el.closest("section[data-mw-section-id]") || now.items[0].el.closest(".mw-heading") || now.items[0].el;
      first.parentNode.insertBefore(now.allButton, first);
    }
    now.allButton.hidden = !now.folding;
    doc.documentElement.classList.toggle("faya-folds-on", now.folding);
    now.folds.forEach(function (fold) {
      if (now.folding) {
        fold.button.className = "faya-fold-button";
        fold.button.setAttribute("role", "button");
        fold.button.setAttribute("tabindex", "0");
        fold.button.setAttribute("aria-controls", fold.box.id);
        setFold(fold, now.opened[fold.id] === true);
      } else {
        fold.button.className = "";
        ["role", "tabindex", "aria-controls", "aria-expanded"].forEach(function (name) { fold.button.removeAttribute(name); });
        fold.box.removeAttribute("hidden");
      }
    });
  }

  // Opens the section that holds a place in the article (a note, or a link to a section). True if it was folded.
  function openAt(id) {
    if (!now || !now.folding || !id) return false;
    var el = now.doc.getElementById(id);
    if (!el) return false;
    var was = false;
    now.folds.forEach(function (fold) {
      if ((fold.id === id || fold.box.contains(el)) && fold.box.hasAttribute("hidden")) { setFold(fold, true, true); was = true; }
    });
    return was;
  }

  function openAndShow() {
    var id = idOf(now.win.location.hash);
    if (openAt(id)) now.doc.getElementById(id).scrollIntoView();
  }

  // Each article

  function setUp(doc, win) {
    var items = headingsOf(doc);
    var text = doc.getElementById("mw-content-text");
    var from = text && (text.getAttribute("lang") || (text.querySelector("[lang]") || doc.documentElement).getAttribute("lang")) ||
      doc.documentElement.lang || "en";
    var lang = from.split("-")[0].toLowerCase();
    if (!WORDS[lang]) lang = "en";
    var page = win.location.pathname;
    now = { doc: doc, win: win, items: items, all: flat(items), folds: [], lang: lang, words: WORDS[lang],
      opened: opened[page] || (opened[page] = {}) };
    foldSections();
    openAndShow();
    drawList();
    if (now.all.length < FEWEST) return;
    var waiting = false;
    win.addEventListener("scroll", function () {
      if (waiting || !nav) return;
      waiting = true;
      win.requestAnimationFrame(function () { waiting = false; if (now && now.doc === doc) { place(); mark(); } });
    }, { passive: true });
    win.addEventListener("hashchange", openAndShow);
    // Before the browser follows a link to a place in this article, open its section.
    doc.addEventListener("click", function (event) {
      var link = event.target.closest ? event.target.closest("a[href]") : null;
      if (link && link.hash && link.pathname === win.location.pathname) openAt(idOf(link.hash));
    }, true);
    // Paper has no folds.
    win.addEventListener("beforeprint", function () {
      now.folds.forEach(function (fold) { fold.box.removeAttribute("hidden"); });
    });
    win.addEventListener("afterprint", function () { if (now.folding) foldSections(); });
  }

  // The frame's page is ready before its pictures are, so look for it instead of waiting for "load".
  var looking = null;
  function look() {
    if (looking) clearTimeout(looking);
    looking = null;
    var doc = null;
    var win = null;
    try { win = frame.contentWindow; doc = frame.contentDocument; } catch (e) { /* a PDF, in Firefox */ }
    if (!doc) { now = null; removeList(); return; }
    if (now && now.doc === doc) return;
    if (doc.readyState === "loading" || !doc.body) { looking = setTimeout(look, 60); return; }
    now = null;
    win.addEventListener("pagehide", function () { looking = setTimeout(look, 60); });
    try { setUp(doc, win); } catch (e) { now = null; removeList(); if (window.console) console.error(e); }
  }
  frame.addEventListener("load", look);
  look();

  function changed() {
    if (!now) return;
    foldSections();
    drawList();
  }
  if (wide.addEventListener) wide.addEventListener("change", changed);
  else wide.addListener(changed);
  window.addEventListener("resize", place);
  if (window.ResizeObserver) new ResizeObserver(place).observe(frame);
})();
