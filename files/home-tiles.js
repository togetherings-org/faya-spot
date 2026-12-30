  // The box's apps, in the home page's groups (#13), for the home page and the box toolbar's Apps menu.
  // The recipe writes this file into both (steps/85-box-toolbar.sh, steps/86-home-page.sh). It reads
  // what IIAB's home page reads: its menu (/home/menu.json), each tile's file (menu-defs), and the
  // addresses of the apps IIAB serves on ports of their own (/js-menu/config.json). Each tile's
  // address is worked out as IIAB's home page does it (js-menu.js), so a tile goes where it went.
  // Groups are IIAB's own "tabs" (tab_names, menu_items_1, menu_items_2, ...), in the order of
  // tab_order (ours) when it's there; tab_start_closed (ours) lists the ones that start closed.
  var FayaTiles = (function () {
    var IMAGES = "/js-menu/menu-files/images/";
    var DEFS = "/js-menu/menu-files/menu-defs/";
    var cache = null;

    function getJSON(url) {
      return window.fetch(url, { credentials: "same-origin", cache: "no-cache" }).then(function (r) {
        if (!r.ok) throw new Error(url + ": " + r.status);
        return r.json();
      });
    }
    function maybe(promise, fallback) {
      return promise.then(null, function () { return fallback; });
    }

    // Is a USB stick plugged in? The box lists its sticks at /faya-spot/usb/ (steps/89-home-page.sh). null when it
    // doesn't, since an admin wants the tile there all the time (FAYA_HOME_PAGE_USB_ALWAYS).
    function usb() {
      return maybe(getJSON("/faya-spot/usb/").then(function (list) { return Array.isArray(list) ? list.length > 0 : null; }), null);
    }

    // A tile's address, as IIAB's calc*Link and calcItemHtml work it out. null: no link.
    function address(def, config, zims) {
      var host = window.location.protocol + "//" + window.location.hostname;
      var use = def.intended_use, href = null, start = def.start_url || "";
      if (use === "zim") {
        var zim = zims[def.zim_name];
        if (!zim || !zim.file_name) return null; // not on this box
        href = (config.kiwixUrl || host + ":" + config.kiwixPort + "/") + zim.file_name + "/";
      } else if (use === "html") {
        href = "/modules/" + (def.moddir || "");
      } else if (use === "webroot") {
        href = "/";
      } else if (use === "external") {
        return start || null;
      } else if (use === "kolibri") {
        href = config.kolibriUrl || host + ":" + (config[def.lang + "-kolibriPort"] || config.kolibriPort) + "/";
        if (def.kolibri_channel_id) href += "/learn/#/topics/t/" + def.kolibri_channel_id;
      } else if (use === "map") {
        href = "/osm-vector-maps/";
        start = start || "viewer";
      } else if (use === "download") {
        href = "/files/" + (def.download_folder || "");
        if (def.download_file) start = def.download_file;
      } else {
        var ports = { calibre: "calibrePort", calibreweb: "calibreWebPort", cups: "cupsPort", nodered: "noderedPort",
          internetarchive: "internetarchivePort", azuracast: "azuracastPort", kalite: def.lang + "-kalitePort" };
        if (!ports[use] || !config[ports[use]]) return null; // "info" tiles, and anything unknown
        href = host + ":" + config[ports[use]];
      }
      if (start) {
        if (href.charAt(href.length - 1) === "/") href = href.slice(0, -1);
        href += start.charAt(0) === "/" ? start : "/" + start;
      }
      return href;
    }

    function slug(name) {
      return String(name).toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "") || "group";
    }

    // Promise of { name, groups: [{ id, name, closed, tiles: [{ name, title, description, lang, href,
    // logo }] }], grouped (false when the menu has no groups), langs (the tiles' languages), usb }.
    // The USB stick's tile is left out while no stick is plugged in.
    function load(fresh) {
      if (cache && !fresh) return cache;
      cache = Promise.all([
        getJSON("/home/menu.json"),
        maybe(getJSON("/js-menu/config.json"), {}),
        maybe(getJSON("/common/assets/zim_version_idx.json"), {}),
        usb()
      ]).then(function (got) {
        var menu = got[0], config = got[1], zims = got[2];
        var names = Array.isArray(menu.tab_names) ? menu.tab_names : [];
        var grouped = menu.multi_tab === true && names.length > 0;
        var count = grouped ? names.length : 1;
        var order = [];
        (Array.isArray(menu.tab_order) ? menu.tab_order : []).forEach(function (n) {
          if (n >= 1 && n <= count && order.indexOf(n) < 0) order.push(n);
        });
        for (var n = 1; n <= count; n++) if (order.indexOf(n) < 0) order.push(n);
        var closed = Array.isArray(menu.tab_start_closed) ? menu.tab_start_closed : [];
        // IIAB adds an app it doesn't find in its first group there, even when it's in another group,
        // so an app in the first group and another shows only in the other.
        var wanted = {}, elsewhere = {};
        order.forEach(function (n) {
          (menu["menu_items_" + n] || []).forEach(function (item) {
            wanted[item] = true;
            if (n !== 1) elsewhere[item] = true;
          });
        });
        var seen = {};
        var defs = {};
        return Promise.all(Object.keys(wanted).map(function (item) {
          return maybe(getJSON(DEFS + encodeURIComponent(item) + ".json"), null).then(function (def) { defs[item] = def; });
        })).then(function () {
          var langs = [];
          var groups = order.map(function (n) {
            var name = grouped ? String(names[n - 1] || "") : "";
            var tiles = [];
            (menu["menu_items_" + n] || []).forEach(function (item) {
              var def = defs[item];
              if (got[3] === false && /-usb$/.test(item)) return;
              if (!def || seen[item] || (n === 1 && grouped && elsewhere[item])) return;
              seen[item] = true;
              var lang = def.lang || item.split("-")[0];
              if (langs.indexOf(lang) < 0) langs.push(lang);
              tiles.push({
                name: item, title: String(def.title || item), description: String(def.description || ""),
                lang: lang, href: address(def, config, zims), logo: def.logo_url ? IMAGES + def.logo_url : ""
              });
            });
            return { number: n, id: slug(name), name: name, closed: closed.indexOf(n) >= 0, tiles: tiles };
          });
          return { groups: groups, grouped: grouped, langs: langs, menu: menu, config: config, usb: got[3] };
        });
      });
      cache.then(null, function () { cache = null; });
      return cache;
    }

    // The tile for the page we're on: the one whose address is the longest start of this page's. Without one, its app's
    // group and no tile: a book's own page, for example, is in the group with Books and Videos.
    function current(groups) {
      var here = window.location.pathname, best = null, bestLength = 0, near = null;
      groups.forEach(function (group) {
        group.tiles.forEach(function (tile) {
          if (!tile.href) return;
          var a = document.createElement("a");
          a.href = tile.href;
          if (a.host !== window.location.host) return;
          var path = a.pathname.replace(/\/(index\.html?|stored)?$/, ""); // "stored": Calibre-Web's usual order
          if (!near && path && here.split("/")[1] === path.split("/")[1]) near = { group: group, tile: null };
          if (path && (here === path || here.indexOf(path + "/") === 0) && path.length > bestLength) {
            best = { group: group, tile: tile };
            bestLength = path.length;
          }
        });
      });
      return best || near;
    }

    // This device's settings, kept by the box toolbar's account menu and read by the home page.
    // Languages use IIAB's own key, so IIAB's home page and ours agree.
    var THEME = "faya-spot-theme", TILES = "faya-spot-tiles", LANGS = "selected_langs";
    function get(key) {
      try { return window.localStorage.getItem(key); } catch (e) { return null; }
    }
    function set(key, value) {
      try {
        if (value) window.localStorage.setItem(key, value); else window.localStorage.removeItem(key);
      } catch (e) { /* private mode */ }
      try { window.dispatchEvent(new window.CustomEvent("faya-spot-settings")); } catch (e) { /* old browser */ }
    }
    var settings = {
      theme: function () { var t = get(THEME); return t === "light" || t === "dark" ? t : "auto"; },
      setTheme: function (t) { set(THEME, t === "light" || t === "dark" ? t : ""); },
      shownTheme: function () {
        var t = settings.theme();
        if (t !== "auto") return t;
        return window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
      },
      tiles: function () { var t = get(TILES); return t === "full" || t === "names" ? t : "auto"; },
      setTiles: function (t) { set(TILES, t === "full" || t === "names" ? t : ""); },
      langs: function () { var l = get(LANGS); return l ? l.split(",") : []; },
      setLangs: function (list) { set(LANGS, (list || []).join(",")); },
      shows: function (tile) { var l = settings.langs(); return !l.length || l.indexOf(tile.lang) >= 0; }
    };

    // Language names, from IIAB's list (lang_codes.json, by three-letter code).
    var langNames = null;
    function langName(code) {
      if (!langNames) {
        langNames = maybe(getJSON("/common/assets/lang_codes.json"), {}).then(function (all) {
          var names = {};
          Object.keys(all).forEach(function (k) {
            var l = all[k] || {};
            if (l.iso2) names[l.iso2] = l.locname || l.engname || l.iso2;
            names[k] = l.locname || l.engname || k;
          });
          return names;
        });
      }
      return langNames.then(function (names) { return names[code] || code; });
    }

    return { load: load, usb: usb, current: current, settings: settings, langName: langName };
  })();
