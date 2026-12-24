// faya-spot (github.com/togetherings-org/faya-spot): the home page (#13), written by install.sh
// (steps/86-home-page.sh) with files/home-tiles.js put in where it says so below.
// - The apps in their groups, each group opening and closing (all open at first except those the
//   menu starts closed; each person's choice is kept on their device). /home/#library opens one.
// - Search across the box: the apps themselves, Kiwix's sites, Calibre-Web's books and videos,
//   Kolibri's lessons, Maps' places, and (signed in) the person's own Nextcloud files.
// - Feedback goes to IIAB's own feedback list (the Admin Console shows it); Power off shows only when
//   IIAB's settings allow it; and visitors' clocks go to IIAB's time address as IIAB's page does it.
// The box toolbar (steps/85-box-toolbar.sh) draws itself in the header's #box-toolbar-slot.
(function () {
  "use strict";
  // @include home-tiles.js

  var CLOSED = "faya-spot-home-closed"; // the groups each person closed or opened, on their device
  var data = null;

  function el(tag, props, children) {
    var e = document.createElement(tag);
    if (props) Object.keys(props).forEach(function (k) {
      if (k === "text") e.textContent = props[k];
      else if (k === "class") e.className = props[k];
      else e.setAttribute(k, props[k]);
    });
    (children || []).forEach(function (c) { if (c) e.appendChild(typeof c === "string" ? document.createTextNode(c) : c); });
    return e;
  }
  var CHEV = '<svg class="chev" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="m5 9 7 7 7-7"/></svg>';

  function remembered() {
    try { return JSON.parse(window.localStorage.getItem(CLOSED) || "{}") || {}; } catch (e) { return {}; }
  }
  function remember(id, closed) {
    var all = remembered();
    all[id] = closed;
    try { window.localStorage.setItem(CLOSED, JSON.stringify(all)); } catch (e) { /* private mode */ }
  }

  // Settings for this device (the box toolbar's account menu changes them).
  function applySettings() {
    var s = FayaTiles.settings;
    document.documentElement.setAttribute("data-theme", s.shownTheme());
    var tiles = s.tiles();
    document.body.classList.toggle("full", tiles === "full");
    document.body.classList.toggle("names", tiles === "names");
    if (data) drawGroups();
  }

  function plate(tile) {
    var ours = /\/faya-spot-[^\/]*\.svg$/.test(tile.logo);
    var p = el("span", { class: ours ? "plate full" : "plate", "aria-hidden": "true" });
    if (tile.logo) {
      var img = el("img", { src: tile.logo, alt: "", loading: "lazy" });
      img.addEventListener("error", function () { p.className = "plate"; p.textContent = ""; p.appendChild(el("span", { class: "letter", text: letter(tile.title) })); });
      p.appendChild(img);
    } else {
      p.appendChild(el("span", { class: "letter", text: letter(tile.title) }));
    }
    return p;
  }
  function letter(title) { return (Array.from(String(title).trim())[0] || "?").toUpperCase(); }

  function tileLink(tile) {
    var text = el("span", null, [el("span", { class: "title", text: tile.title }),
      tile.description ? el("span", { class: "desc", text: tile.description }) : null]);
    return tile.href ? el("a", { class: "tile", href: tile.href }, [plate(tile), text]) : el("span", { class: "tile" }, [plate(tile), text]);
  }

  function drawGroups() {
    var box = document.getElementById("groups");
    var kept = remembered();
    box.textContent = "";
    var shown = 0;
    data.groups.forEach(function (group) {
      var tiles = group.tiles.filter(FayaTiles.settings.shows);
      if (!tiles.length) return;
      shown++;
      var list = el("ul", { class: "tiles", id: "tiles-" + group.id });
      tiles.forEach(function (tile) { list.appendChild(el("li", null, [tileLink(tile)])); });
      if (!data.grouped) {
        box.appendChild(el("section", { class: "group ungrouped" }, [list]));
        return;
      }
      var closed = group.id in kept ? kept[group.id] : group.closed;
      var button = el("button", { type: "button", "aria-expanded": closed ? "false" : "true", "aria-controls": list.id });
      button.innerHTML = CHEV;
      button.appendChild(document.createTextNode(group.name + " "));
      button.appendChild(el("span", { class: "count", text: "(" + tiles.length + ")" }));
      var section = el("section", { class: "group" + (closed ? " closed" : ""), id: group.id }, [el("h2", null, [button]), list]);
      button.addEventListener("click", function () {
        var nowClosed = !section.classList.contains("closed");
        setOpen(section, !nowClosed);
        remember(group.id, nowClosed);
      });
      box.appendChild(section);
    });
    if (!shown) box.appendChild(el("p", { class: "empty", text: "No apps to show yet." }));
    document.querySelector(".tools").hidden = !data.grouped || shown < 2;
  }
  function setOpen(section, open) {
    section.classList.toggle("closed", !open);
    section.querySelector("h2 button").setAttribute("aria-expanded", open ? "true" : "false");
  }

  // The USB stick's tile comes and goes with the stick, on pages that are already open too.
  function checkUsb() {
    if (!data || data.usb === null || document.hidden) return;
    FayaTiles.usb().then(function (here) {
      if (here === null || here === data.usb) return;
      return FayaTiles.load(true).then(function (got) {
        var focused = document.activeElement && document.activeElement.getAttribute("href");
        data = got;
        drawGroups();
        if (!focused) return;
        document.querySelectorAll("#groups a.tile").forEach(function (a) {
          if (a.getAttribute("href") === focused) a.focus({ preventScroll: true });
        });
      });
    }).then(null, function () { /* the box isn't answering: the next check may */ });
  }

  // /home/#library: that group, opened.
  function openFromAddress() {
    var id = decodeURIComponent(window.location.hash.slice(1));
    if (!id) return;
    var section = document.getElementById(id);
    if (!section || !section.classList.contains("group")) return;
    setOpen(section, true);
    remember(id, false);
    section.scrollIntoView();
    section.querySelector("h2 button").focus({ preventScroll: true });
  }

  document.addEventListener("click", function (event) {
    var all = event.target.closest && event.target.closest("[data-all]");
    if (!all) return;
    var open = all.getAttribute("data-all") === "open";
    document.querySelectorAll("section.group:not(.ungrouped)").forEach(function (section) {
      setOpen(section, open);
      remember(section.id, !open);
    });
  });

  // Search across the box. Each source answers in its own time, missing apps are left out, and a
  // source that fails says nothing.
  function search(query) {
    var results = document.getElementById("results");
    var apps = document.getElementById("apps");
    results.textContent = "";
    if (!query) { results.hidden = true; apps.hidden = false; return; }
    results.hidden = false;
    apps.hidden = true;
    var back = el("button", { type: "button", class: "back", text: "Back to all apps" });
    back.addEventListener("click", function () {
      document.querySelector(".search input").value = "";
      window.history.pushState(null, "", "/home/");
      search("");
    });
    results.appendChild(el("p", null, [back]));
    results.appendChild(el("h2", { text: "Results for \u201c" + query + "\u201d" }));
    var status = el("p", { class: "loading", role: "status", text: "Searching…" });
    results.appendChild(status);
    var sources = [];
    var has = function (test) {
      return data.groups.some(function (g) { return g.tiles.some(function (t) { return test(t); }); });
    };
    var named = function (n) { return function (t) { return t.name.replace(/^[a-z]+-/, "") === n; }; };
    var tileFor = function (n) {
      var found = null;
      data.groups.forEach(function (g) { g.tiles.forEach(function (t) { if (!found && named(n)(t)) found = t; }); });
      return found;
    };

    sources.push({ title: "Apps", run: function () {
      var q = query.toLowerCase(), list = [];
      data.groups.forEach(function (g) {
        g.tiles.forEach(function (t) {
          if (t.href && FayaTiles.settings.shows(t) && (t.title + " " + t.description).toLowerCase().indexOf(q) >= 0) {
            list.push({ title: t.title, href: t.href, where: g.name, snippet: t.description });
          }
        });
      });
      return Promise.resolve({ items: list });
    } });
    var lessons = tileFor("kolibri");
    if (lessons) sources.push({ title: lessons.title, run: function () { return kolibri(query); } });
    if (has(function (t) { return /^\/kiwix\//.test(t.href || ""); })) {
      sources.push({ title: "Wikipedia and other sites", run: function () { return kiwix(query); } });
    }
    var books = tileFor("calibreweb");
    if (books) sources.push({ title: books.title, run: function () { return calibre("/books", query); } });
    var videos = tileFor("faya_spot_videos");
    if (videos) sources.push({ title: videos.title, run: function () { return calibre("/videos", query); } });
    var maps = tileFor("osm_viewer_v2");
    if (maps) sources.push({ title: maps.title, run: function () { return places(query); } });
    var files = tileFor("nextcloud");
    if (files) sources.push({ title: "Your files", run: function () { return nextcloud(query); } });

    var boxes = sources.map(function (s) {
      var box = el("section", { class: "source", hidden: "" }, [el("h3", { text: s.title })]);
      results.appendChild(box);
      return box;
    });
    var waiting = sources.length, found = 0;
    sources.forEach(function (s, i) {
      s.run().then(function (got) {
        if (!got || !got.items || !got.items.length) return;
        found++;
        var box = boxes[i], list = el("ul");
        got.items.slice(0, 5).forEach(function (item) {
          list.appendChild(el("li", null, [el("a", { href: item.href, text: item.title }),
            item.where ? el("span", { class: "where", text: item.where }) : null,
            item.snippet ? el("span", { class: "snippet", text: item.snippet }) : null]));
        });
        box.appendChild(list);
        if (got.more) box.appendChild(el("a", { class: "more", href: got.more, text: "More in " + s.title }));
        box.hidden = false;
      }).then(null, function () { /* that source isn't answering */ }).then(function () {
        waiting--;
        if (!waiting) status.textContent = found ? "" : "Nothing found for \u201c" + query + "\u201d.";
      });
    });
  }

  function text(html) {
    var d = document.createElement("div");
    d.innerHTML = String(html || "");
    return d.textContent.replace(/\s+/g, " ").trim();
  }
  function clip(s, n) { s = String(s || ""); return s.length > n ? s.slice(0, n - 1).replace(/\s+\S*$/, "") + "…" : s; }
  function xml(url, init) {
    return window.fetch(url, init || { credentials: "same-origin" }).then(function (r) {
      if (!r.ok) throw new Error(r.status);
      return r.text();
    }).then(function (t) { return new window.DOMParser().parseFromString(t, "application/xml"); });
  }
  function child(node, name) {
    for (var c = node.firstElementChild; c; c = c.nextElementSibling) if (c.localName === name) return c;
    return null;
  }

  // Kiwix: full-text search across all its sites, shown in its reader.
  function kiwix(query) {
    var q = encodeURIComponent(query);
    return xml("/kiwix/search?pattern=" + q + "&format=xml&pageLength=5").then(function (doc) {
      var items = [];
      Array.prototype.forEach.call(doc.getElementsByTagName("item"), function (item) {
        var link = (child(item, "link") || {}).textContent || "";
        var m = /^\/kiwix\/content\/(.+)$/.exec(link);
        var book = child(item, "book");
        items.push({
          title: (child(item, "title") || {}).textContent || link,
          href: m ? "/kiwix/viewer#" + m[1] : link,
          where: book && child(book, "title") ? child(book, "title").textContent : "",
          snippet: clip(text((child(item, "description") || {}).textContent), 160)
        });
      });
      return { items: items, more: "/kiwix/search?pattern=" + q };
    });
  }

  // Calibre-Web (books, and videos): its catalogue's search (OPDS), which needs no sign-in.
  function calibre(base, query) {
    var q = encodeURIComponent(query);
    return xml(base + "/opds/search/" + q).then(function (doc) {
      var items = [];
      Array.prototype.forEach.call(doc.getElementsByTagName("entry"), function (entry) {
        var id = null;
        Array.prototype.forEach.call(entry.getElementsByTagName("link"), function (l) {
          var m = /\/opds\/(?:download|cover|thumb_240_240)\/(\d+)\//.exec(l.getAttribute("href") || "");
          if (m && !id) id = m[1];
        });
        var author = entry.getElementsByTagName("author")[0];
        items.push({
          title: (child(entry, "title") || {}).textContent || "",
          href: id ? base + "/book/" + id : base + "/search?query=" + q,
          where: author && child(author, "name") ? child(author, "name").textContent : "",
          snippet: clip(text((child(entry, "content") || child(entry, "summary") || {}).textContent), 160)
        });
      });
      return { items: items, more: base + "/search?query=" + q };
    });
  }

  // Kolibri: its own search, of the channels on the box.
  function kolibri(query) {
    var q = encodeURIComponent(query);
    return window.fetch("/kolibri/api/content/contentnode_search/?search=" + q + "&max_results=8", { credentials: "same-origin" })
      .then(function (r) { if (!r.ok) throw new Error(r.status); return r.json(); })
      .then(function (got) {
        var items = (got.results || []).filter(function (n) { return n.available !== false; }).map(function (n) {
          return {
            title: n.title,
            href: "/kolibri/learn/#/topics/" + (n.kind === "topic" ? "t/" : "c/") + n.id,
            snippet: clip(n.description, 160)
          };
        });
        return { items: items, more: "/kolibri/learn/#/library?keywords=" + q };
      });
  }

  // Maps: the places Maps itself searches, from its own search files.
  var placeIndex = null;
  function places(query) {
    if (!placeIndex) {
      placeIndex = import("/maps/static-search/static_search.js").then(function (m) {
        return new m.AddressTextualIndex({
          baseURL: "/maps/static-search/world-map", cacheKey: "pop-1k-cities",
          map: { getCenter: function () { return { lng: -11.8, lat: 8.5 }; } } // nearest Sierra Leone first
        });
      });
      placeIndex.then(null, function () { placeIndex = null; });
    }
    return placeIndex.then(function (index) { return index.search(query); }).then(function (found) {
      return {
        items: (found || []).map(function (p) {
          return {
            title: p.name, where: [p.admin1, p.country].filter(Boolean).join(", "),
            href: "/maps/#" + Number(p.lat).toFixed(4) + "/" + Number(p.lon).toFixed(4) + "/0/0/11"
          };
        }),
        more: "/maps/"
      };
    });
  }

  // Nextcloud: the person's own files, only when they're signed in there.
  function nextcloud(query) {
    var q = encodeURIComponent(query);
    return window.fetch("/nextcloud/ocs/v2.php/search/providers/files/search?term=" + q + "&limit=5&format=json", {
      credentials: "same-origin", redirect: "manual", headers: { "OCS-APIRequest": "true", Accept: "application/json" }
    }).then(function (r) { if (!r.ok) throw new Error(r.status); return r.json(); }).then(function (got) {
      var entries = (got && got.ocs && got.ocs.data && got.ocs.data.entries) || [];
      return {
        items: entries.map(function (e) { return { title: e.title, href: e.resourceUrl, where: e.subline }; }),
        more: "/nextcloud/apps/files/?dir=/&search=" + q
      };
    });
  }

  // Feedback, to IIAB's own list.
  function feedback() {
    var dialog = document.getElementById("feedback");
    var form = document.getElementById("feedback-form");
    var message = document.getElementById("feedback-message");
    var send = document.getElementById("feedback-send");
    if (!dialog.showModal) { document.getElementById("feedback-open").hidden = true; return; }
    document.getElementById("feedback-open").addEventListener("click", function () {
      message.textContent = "";
      message.className = "message";
      send.disabled = false;
      dialog.showModal();
    });
    document.getElementById("feedback-cancel").addEventListener("click", function () { dialog.close(); });
    form.addEventListener("submit", function (event) {
      event.preventDefault();
      send.disabled = true;
      var body = new window.URLSearchParams();
      body.set("name", form.elements.name.value.trim());
      body.set("email", "");
      body.set("about_you", "");
      body.set("rating", "0");
      body.set("comments", form.elements.comments.value.trim());
      window.fetch("/js-menu/menu-files/services/record_feedback.php", { method: "POST", body: body, credentials: "same-origin" })
        .then(function (r) { return r.json(); })
        .then(function (answer) {
          if (answer !== "SUCCESS") throw new Error(answer);
          message.textContent = "Thank you. Your feedback was sent.";
          message.className = "message good";
          form.reset();
          window.setTimeout(function () { dialog.close(); }, 2500);
        })
        .then(null, function () {
          message.textContent = "Your feedback couldn't be sent. Please try again later.";
          message.className = "message bad";
          send.disabled = false;
        });
    });
  }

  // Visitors' clocks, sent as IIAB's home page sends them (to the same devices) while the menu's
  // allow_server_time_update is on; the box decides what to do with them.
  function sendTime(menu) {
    if (!menu.allow_server_time_update) return;
    var ua = window.navigator.userAgent;
    if (!(/Android|webOS|iPhone|iPad|iPod|BlackBerry|Windows Phone/i.test(ua) || ua.indexOf("Win64") >= 0 ||
      window.navigator.platform === "MacIntel")) return;
    var body = new window.URLSearchParams();
    body.set("user_agent", ua);
    body.set("user_utc_datetime", new Date().toISOString().substr(0, 19) + "Z");
    body.set("user_timezone", Intl.DateTimeFormat().resolvedOptions().timeZone || "");
    window.fetch("/js-menu/menu-files/services/set-server-time.php", { method: "POST", body: body, credentials: "same-origin" })
      .then(null, function () { /* the box will hear from someone else */ });
  }

  function start() {
    applySettings();
    feedback();
    window.addEventListener("faya-spot-settings", applySettings);
    window.addEventListener("storage", applySettings);
    if (window.matchMedia) {
      var dark = window.matchMedia("(prefers-color-scheme: dark)");
      if (dark.addEventListener) dark.addEventListener("change", applySettings);
    }
    FayaTiles.load().then(function (got) {
      data = got;
      var menu = got.menu;
      if (menu.menu_lang) document.documentElement.lang = menu.menu_lang;
      var power = document.getElementById("power-off");
      var allowed = String(got.config.allow_www_data_poweroff).toLowerCase() === "true";
      if (allowed && menu.allow_poweroff) {
        power.textContent = menu.poweroff_prompt || "Power off";
        power.hidden = false;
      }
      drawGroups();
      openFromAddress();
      var query = new window.URLSearchParams(window.location.search).get("q") || "";
      document.querySelector(".search input").value = query;
      if (query) search(query.trim());
      sendTime(menu);
      window.setInterval(checkUsb, 60000);
      document.addEventListener("visibilitychange", checkUsb);
      window.addEventListener("pageshow", function (event) { if (event.persisted) checkUsb(); });
    }, function () {
      document.getElementById("groups").textContent = "The list of apps couldn't be loaded. Please reload the page.";
    });
    window.addEventListener("hashchange", openFromAddress);
    window.addEventListener("popstate", function () {
      var query = new window.URLSearchParams(window.location.search).get("q") || "";
      document.querySelector(".search input").value = query;
      if (data) search(query.trim());
    });
    document.querySelector(".search").addEventListener("submit", function (event) {
      event.preventDefault();
      if (!data) return;
      var query = document.querySelector(".search input").value.trim();
      window.history.pushState(null, "", query ? "/home/?q=" + encodeURIComponent(query) : "/home/");
      search(query);
    });
  }
  start();
})();
