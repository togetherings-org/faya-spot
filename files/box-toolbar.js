// faya-spot (github.com/togetherings-org/faya-spot): the box toolbar (#13).
// nginx adds this script to every page the box serves (steps/85-box-toolbar.sh), and the recipe puts
// files/home-tiles.js in where it says so below. It ties the box's apps together with two buttons,
// which look the same in the home page's header as they do floating at the top of an app's pages:
// - Apps: the home page (named by FAYA_HOME_LINK_NAME), then the home page's groups, each
//   opening in place to list its apps. The group of the app you're in starts open.
// - Account: who is signed in, by their first name (what comes before a space, cut off if long), or
//   only its initial where FAYA_BOX_TOOLBAR_NAMES says "initial" and on phones. Its menu shows the
//   whole name, which of the box's apps that sign in with Kolibri they're signed in to (with a link
//   to sign in to the others), Sign out (of the app and Kolibri together), and settings for this
//   device: the theme, the languages of content, and whether tiles show their descriptions.
// - On Calibre-Web's and Nextcloud's sign-in pages, "Sign in with Kolibri" comes first, and the name
//   and password form folds away for admins.
// - On AWStats, its sidebar.
// It stays out of frames (Kolibri shows lessons and games in frames). It draws itself in a shadow
// root, so the apps' styles don't reach it, and its styles stay out of the apps. Where it floats on
// each app's pages is set by FAYA_BOX_TOOLBAR_POSITIONS; on the home page it sits in the header.
//
// People sign in to the box's apps with Kolibri (togetherings-org/plans#25), but each app keeps its
// own sign-in, so the toolbar also keeps them in step with Kolibri: when the person signed in to
// Kolibri changes (someone else signs in, they sign out, or Kolibri's sign-in times out after a while
// unused), it signs out of all the apps that person had signed in to, from whichever page is open. While someone uses any app, it tells Kolibri, so
// Kolibri's sign-in doesn't time out under them. Kolibri's side is in files/faya_spot_home/urls.py;
// without it, the toolbar only shows the app's own name.
(function () {
  "use strict";
  var LABEL = "Home"; // the recipe writes FAYA_HOME_LINK_NAME here ("Faya Home" on faya.spot)
  var POSITIONS = {}; // the recipe writes FAYA_BOX_TOOLBAR_POSITIONS here, as {"nextcloud": "right:20%"}
  var NAMES = {}; // the recipe writes FAYA_BOX_TOOLBAR_NAMES here, as {"nextcloud": "initial"}
  var FIRST_NAME_MAX = 12; // characters of the first name before it's cut off
  var KOLIBRI = "/kolibri";
  var ACCENT = "#1f4480"; // the same blue as Edugame's
  var FONT = "system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif";
  if (window.top !== window.self || window.FayaBoxToolbar) return;
  window.FayaBoxToolbar = true;
  var script = document.currentScript;
  var NONCE = script ? script.nonce || script.getAttribute("nonce") || "" : "";
  var path = window.location.pathname;
  var onHome = path === "/" || path === "/home" || path.indexOf("/home/") === 0;
  var onKolibri = path === KOLIBRI || path.indexOf(KOLIBRI + "/") === 0;
  var area = "/" + (path.split("/")[1] || "");

  // @include home-tiles.js

  var ICONS = {
    home: '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false" class="i line"><path d="M3.5 11 12 4l8.5 7v8.5a1 1 0 0 1-1 1H15v-6H9v6H4.5a1 1 0 0 1-1-1z"/></svg>',
    apps: '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false" class="i fill"><circle cx="5" cy="5" r="2.3"/><circle cx="12" cy="5" r="2.3"/><circle cx="19" cy="5" r="2.3"/><circle cx="5" cy="12" r="2.3"/><circle cx="12" cy="12" r="2.3"/><circle cx="19" cy="12" r="2.3"/><circle cx="5" cy="19" r="2.3"/><circle cx="12" cy="19" r="2.3"/><circle cx="19" cy="19" r="2.3"/></svg>',
    user: '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false" class="i line"><circle cx="12" cy="8" r="4"/><path d="M4 21c0-4.4 3.6-7 8-7s8 2.6 8 7"/></svg>',
    caret: '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false" class="i caret"><path d="m5 9 7 7 7-7"/></svg>'
  };

  var STYLE = [
    ":host { all: initial; display: block; }",
    ":host([data-floating]) { position: fixed; top: 0; z-index: 2147483000; }",
    ".bt, .menu { --accent: #1f4480; --on-accent: #ffffff; --line-on-accent: rgba(255,255,255,.45); --surface: #ffffff;",
    "  --link: #1f4480; --accent-edge: #1f4480; --bar-edge: #ffffff;",
    "  --text: #000000; --text2: #4d5156; --edge: #767b82; --line: #dadce0; --soft: #f1f3f4; --good: #007a58;",
    "  --point: #ffffff; --point-edge: #000000; --shadow: rgba(0,0,0,.25); color-scheme: light; }",
    ":host([data-theme=dark]) .bt, :host([data-theme=dark]) .menu { --link: #5b8ce0; --accent-edge: #4a7fd6;",
    "  --bar-edge: #a5c4f4; --surface: #17222e; --text: #ffffff; --text2: #c4ccd5; --edge: #7d8b99;",
    "  --line: #2c3a48; --soft: #1e2b38; --good: #3ccf9f; --point: #000000; --point-edge: #ffffff; --shadow: rgba(0,0,0,.6);",
    "  color-scheme: dark; }",
    "* { box-sizing: border-box; }",
    ".bt { position: relative; display: inline-flex; align-items: stretch; background: var(--accent); color: var(--on-accent);",
    "  border: 1px solid var(--accent-edge); border-radius: 999px; font: 650 14.5px/1.2 " + FONT + "; }",
    ":host([data-floating]) .bt { border-color: var(--bar-edge); border-top: 0; border-radius: 0 0 14px 14px; box-shadow: 0 3px 10px var(--shadow); }",
    ".bt > button { all: unset; box-sizing: border-box; display: inline-flex; align-items: center; gap: 7px; padding: 8px 14px;",
    "  cursor: pointer; border-radius: 999px; color: var(--on-accent); white-space: nowrap; }",
    ":host([data-floating]) .bt > button { padding: 6px 13px 7px; border-radius: 0 0 14px 14px; }",
    ".bt > button + button { border-left: 1px solid var(--line-on-accent); }",
    ".i { width: 1.15em; height: 1.15em; flex: none; }",
    ".i.line { fill: none; stroke: currentColor; stroke-width: 2.2; stroke-linecap: round; stroke-linejoin: round; }",
    ".i.fill { fill: currentColor; }",
    ".i.caret { width: .8em; height: .8em; fill: none; stroke: currentColor; stroke-width: 3; stroke-linecap: round; stroke-linejoin: round; }",
    ".initial { display: none; font-size: 13px; font-weight: 700; }",
    ":host([data-small]) .word { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }",
    ":host([data-small]) .bt > button { padding-left: 11px; padding-right: 11px; }",
    ":host([data-initial]) .account .name { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); }",
    ":host([data-initial]) .account.signed-in .initial { display: inline; }",
    ":host([data-small]) .caret { display: none; }",
    // The pointing outline (the Edugame Kit's), the same for hovering and the keyboard.
    "button:hover, button:focus-visible, a:hover, a:focus-visible, select:hover, select:focus-visible {",
    "  outline: none; box-shadow: 0 0 0 3px var(--point), 0 0 0 6px var(--point-edge); position: relative; z-index: 1; }",
    ".menu { position: absolute; top: calc(100% + 6px); min-width: 17em; max-width: calc(100vw - 16px);",
    "  max-height: calc(100vh - 70px); overflow-y: auto; padding: 10px 14px 12px; background: var(--surface); color: var(--text);",
    "  border: 1px solid var(--edge); border-radius: 10px; box-shadow: 0 6px 18px var(--shadow);",
    "  font: 400 14px/1.4 " + FONT + "; text-align: left; }",
    "[hidden] { display: none !important; }",
    ".apps-menu { left: 0; }",
    ".account-menu { right: 0; }",
    ".menu a { color: var(--link); }",
    ".menu h3 { margin: 12px 0 4px; font-size: 12px; font-weight: 700; text-transform: uppercase; letter-spacing: .04em; color: var(--text2); }",
    ".menu .muted { color: var(--text2); font-size: 13px; }",
    ".menu .name { font-weight: 650; overflow-wrap: anywhere; }",
    ".row { display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 3px 0; }",
    ".menu .row > a, .row > span:first-child { color: var(--text); text-decoration: none; white-space: nowrap; border-radius: 4px; }",
    ".row a[aria-current] { font-weight: 700; }",
    ".ok { color: var(--good); font-weight: 600; white-space: nowrap; font-size: 13px; }",
    ".status a { font-weight: 600; font-size: 13px; }",
    ".wide { display: block; width: 100%; margin-top: 10px; padding: 7px 10px; border-radius: 8px; text-align: center;",
    "  font: 600 14px/1.2 " + FONT + "; text-decoration: none; cursor: pointer; border: 1px solid var(--accent-edge); }",
    ".wide.primary { background: var(--accent); color: var(--on-accent); }",
    ".wide.plain { background: transparent; color: var(--link); }",
    ".setting { display: flex; align-items: center; justify-content: space-between; gap: 10px; padding: 3px 0; }",
    ".setting select { font: inherit; color: var(--text); background: var(--soft); border: 1px solid var(--edge);",
    "  border-radius: 6px; padding: 3px 6px; max-width: 11em; }",
    ".menu .home-link, .menu .tile-link { display: flex; align-items: center; gap: 10px; padding: 4px 6px; margin: 0 -6px;",
    "  color: var(--text); text-decoration: none; border-radius: 6px; }",
    ".home-link { font-weight: 650; padding-bottom: 8px; margin-bottom: 4px; border-bottom: 1px solid var(--line); border-radius: 6px 6px 0 0; }",
    ".tile-link[aria-current] { font-weight: 700; }",
    ".plate { width: 26px; height: 26px; border-radius: 6px; flex: none; background: #fff; display: grid; place-items: center;",
    "  overflow: hidden; border: 1px solid #e3e5e8; }",
    ".plate img { max-width: 22px; max-height: 22px; object-fit: contain; }",
    ".plate .letter { font: 700 13px/1 " + FONT + "; color: #1f4480; }",
    ".group-button { all: unset; box-sizing: border-box; display: flex; align-items: center; gap: 8px; width: calc(100% + 12px);",
    "  margin: 0 -6px; padding: 6px; cursor: pointer; font-weight: 700; border-radius: 6px; color: var(--text); }",
    ".group-button .count { color: var(--text2); font-weight: 400; }",
    ".chev { width: 12px; height: 12px; flex: none; fill: none; stroke: currentColor; stroke-width: 3; stroke-linecap: round; stroke-linejoin: round; transition: transform .15s; }",
    ".group-button[aria-expanded=false] .chev { transform: rotate(-90deg); }",
    ".group-tiles { list-style: none; margin: 0 0 4px; padding: 0 0 0 20px; }",
    ".group-tiles[hidden] { display: none; }",
    "@media (prefers-reduced-motion: reduce) { .chev { transition: none; } }"
  ].join("\n");

  function make(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text) e.textContent = text;
    return e;
  }

  // The page's own program: who is signed in, and its sign-out address.
  function program() {
    var head = document.head;
    if (head && head.getAttribute("data-user")) { // Nextcloud
      var token = head.getAttribute("data-requesttoken") || "";
      return {
        name: head.getAttribute("data-user-displayname") || head.getAttribute("data-user"),
        user: head.getAttribute("data-user"),
        signOut: area + "/logout?requesttoken=" + encodeURIComponent(token)
      };
    }
    var moodle = document.querySelector('.logininfo a[href*="/login/logout.php"]');
    if (moodle) {
      var profile = document.querySelector('.logininfo a[href*="/user/profile.php"]');
      return { name: profile ? profile.textContent.trim() : "", user: profile ? profile.href : "", signOut: moodle.href };
    }
    var cwOut = document.getElementById("logout");
    var cwUser = document.getElementById("top_user");
    if (cwOut && cwUser && cwOut.href) { // Calibre-Web
      var name = cwUser.textContent.trim();
      return { name: name, user: name, signOut: cwOut.href };
    }
    return null;
  }

  // Kolibri's answers: who is signed in there ({id: null} if nobody), or null if we can't tell.
  function kolibri(what, active, done) {
    var request = new XMLHttpRequest();
    request.open("POST", KOLIBRI + "/faya-spot/api/" + what + "/");
    request.setRequestHeader("X-Faya-Spot", "1");
    request.setRequestHeader("Content-Type", "application/x-www-form-urlencoded");
    request.onload = function () {
      var person = null;
      if (request.status === 200) {
        try { person = JSON.parse(request.responseText); } catch (e) { person = null; }
      }
      if (done) done(person && "id" in person ? person : null);
    };
    request.onerror = function () { if (done) done(null); };
    request.send(active ? "active=1" : "");
  }

  var host, root, bar, appsButton, appsMenu, account, accountName, accountInitial, accountMenu;
  var menuSignedIn, menuName, menuHere, menuApps, menuOut, menuSettings;
  var nobody = true; // nobody signed in
  var lastPerson = null; // Kolibri's last answer

  function draw() {
    if (!document.body || host) return;
    host = document.createElement("div");
    host.id = "box-toolbar";
    var slot = onHome ? document.getElementById("box-toolbar-slot") : null;
    root = host.attachShadow ? host.attachShadow({ mode: "open" }) : host;
    if (root.adoptedStyleSheets !== undefined && window.CSSStyleSheet) {
      try {
        var sheet = new window.CSSStyleSheet();
        sheet.replaceSync(STYLE);
        root.adoptedStyleSheets = [sheet];
      } catch (e) { sheet = null; }
    }
    if (!sheet) {
      var style = document.createElement("style");
      if (NONCE) style.setAttribute("nonce", NONCE);
      style.textContent = STYLE;
      root.appendChild(style);
    }
    bar = make("div", "bt");
    bar.setAttribute("role", "navigation");
    bar.setAttribute("aria-label", "Box toolbar");

    appsButton = make("button", "apps");
    appsButton.type = "button";
    appsButton.setAttribute("aria-expanded", "false");
    appsButton.setAttribute("aria-controls", "box-toolbar-apps");
    appsButton.innerHTML = ICONS.apps + '<span class="word">Apps</span>';
    appsMenu = make("div", "menu apps-menu");
    appsMenu.id = "box-toolbar-apps";
    appsMenu.hidden = true;

    account = make("button", "account");
    account.type = "button";
    account.setAttribute("aria-expanded", "false");
    account.setAttribute("aria-controls", "box-toolbar-account");
    account.innerHTML = ICONS.user + '<span class="word name"></span><span class="initial" aria-hidden="true"></span>' + ICONS.caret;
    accountName = account.querySelector(".name");
    accountInitial = account.querySelector(".initial");
    accountMenu = make("div", "menu account-menu");
    accountMenu.id = "box-toolbar-account";
    accountMenu.hidden = true;
    drawAccountMenu();

    bar.appendChild(appsButton);
    bar.appendChild(account);
    bar.appendChild(appsMenu);
    bar.appendChild(accountMenu);
    root.appendChild(bar);

    appsButton.addEventListener("click", function (event) { event.stopPropagation(); toggle(appsMenu, appsButton); });
    account.addEventListener("click", function (event) { event.stopPropagation(); toggle(accountMenu, account); });
    [appsMenu, accountMenu].forEach(function (menu) {
      menu.addEventListener("click", function (event) { event.stopPropagation(); });
    });
    document.addEventListener("click", function () { close(); });
    document.addEventListener("keydown", function (event) {
      if (event.key !== "Escape") return;
      var open = !appsMenu.hidden ? appsButton : !accountMenu.hidden ? account : null;
      if (open) { close(); open.focus(); }
    });

    if (slot) {
      slot.appendChild(host);
    } else {
      host.setAttribute("data-floating", "");
      place();
      document.body.appendChild(host);
    }
    theme();
    narrow();
    showName(null, null);
    if (window.matchMedia) {
      var media = window.matchMedia("(max-width: 480px)");
      if (media.addEventListener) media.addEventListener("change", narrow);
      var dark = window.matchMedia("(prefers-color-scheme: dark)");
      if (dark.addEventListener) dark.addEventListener("change", theme);
    }
    window.addEventListener("faya-spot-settings", settingsChanged);
    window.addEventListener("storage", settingsChanged);
    refresh();
  }

  function settingsChanged() {
    theme();
    drawSettings();
    if (!appsMenu.hidden) drawAppsMenu();
  }
  function theme() {
    if (host) host.setAttribute("data-theme", FayaTiles.settings.shownTheme());
    // Pages made for it take the theme too: the app store's (github.com/togetherings-org/offline-app-store).
    if (typeof window.setPageTheme === "function") window.setPageTheme(FayaTiles.settings.theme());
  }

  function toggle(menu, button) {
    var opening = menu.hidden;
    close();
    if (!opening) return;
    menu.hidden = false;
    button.setAttribute("aria-expanded", "true");
    if (menu === appsMenu) drawAppsMenu(); else { showApps(); drawSettings(); }
    fit(menu);
  }
  function close() {
    if (!appsMenu) return;
    appsMenu.hidden = true;
    accountMenu.hidden = true;
    appsButton.setAttribute("aria-expanded", "false");
    account.setAttribute("aria-expanded", "false");
  }
  // Keep an open menu on the screen when the toolbar sits near an edge.
  function fit(menu) {
    menu.style.transform = "";
    var r = menu.getBoundingClientRect(), shift = 0;
    if (r.right > window.innerWidth - 8) shift = window.innerWidth - 8 - r.right;
    if (r.left + shift < 8) shift = 8 - r.left;
    if (shift) menu.style.transform = "translateX(" + Math.round(shift) + "px)";
  }

  // Where the toolbar floats: FAYA_BOX_TOOLBAR_POSITIONS for this app ("left:N" or "right:N", in % or
  // px), or the centre.
  function place() {
    var m = /^(left|right):(\d+(?:\.\d+)?(?:%|px))$/.exec(POSITIONS[area.slice(1)] || "");
    if (m) {
      host.style.setProperty("left", m[1] === "left" ? m[2] : "auto", "important");
      host.style.setProperty("right", m[1] === "right" ? m[2] : "auto", "important");
      host.style.setProperty("transform", "none", "important");
    } else {
      host.style.setProperty("left", "50%", "important");
      host.style.setProperty("right", "auto", "important");
      host.style.setProperty("transform", "translateX(-50%)", "important");
    }
  }

  // On narrow screens (phones), only the symbols, and the initial instead of the name.
  function small() {
    return !!(window.matchMedia && window.matchMedia("(max-width: 480px)").matches);
  }
  function narrow() {
    if (!host) return;
    var isSmall = small();
    if (isSmall) host.setAttribute("data-small", ""); else host.removeAttribute("data-small");
    var initial = !nobody && (isSmall || NAMES[onHome ? "home" : area.slice(1)] === "initial");
    if (initial) host.setAttribute("data-initial", ""); else host.removeAttribute("data-initial");
  }

  // The Apps menu: the home page, then its groups.
  function drawAppsMenu() {
    appsMenu.textContent = "";
    if (!onHome) {
      var home = make("a", "home-link");
      home.href = "/home/";
      home.innerHTML = ICONS.home;
      home.appendChild(document.createTextNode(LABEL));
      appsMenu.appendChild(home);
    }
    var waiting = make("p", "muted", "Loading the apps…");
    appsMenu.appendChild(waiting);
    FayaTiles.load().then(function (got) {
      waiting.remove();
      var here = onHome ? null : FayaTiles.current(got.groups);
      got.groups.forEach(function (group) {
        var tiles = group.tiles.filter(function (t) { return t.href && FayaTiles.settings.shows(t); });
        if (!tiles.length) return;
        var list = make("ul", "group-tiles");
        tiles.forEach(function (tile) {
          var li = make("li"), a = make("a", "tile-link");
          a.href = tile.href;
          if (here && here.tile === tile) a.setAttribute("aria-current", "page");
          a.appendChild(plate(tile));
          a.appendChild(document.createTextNode(tile.title));
          li.appendChild(a);
          list.appendChild(li);
        });
        if (!got.grouped) {
          list.style.paddingLeft = "0";
          appsMenu.appendChild(list);
          return;
        }
        var open = !!(here && here.group === group);
        var button = make("button", "group-button");
        button.type = "button";
        button.setAttribute("aria-expanded", open ? "true" : "false");
        button.innerHTML = '<svg class="chev" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="m5 9 7 7 7-7"/></svg>';
        button.appendChild(document.createTextNode(group.name + " "));
        button.appendChild(make("span", "count", "(" + tiles.length + ")"));
        list.hidden = !open;
        button.addEventListener("click", function () {
          list.hidden = !list.hidden;
          button.setAttribute("aria-expanded", list.hidden ? "false" : "true");
          fit(appsMenu);
        });
        appsMenu.appendChild(button);
        appsMenu.appendChild(list);
      });
      fit(appsMenu);
    }, function () {
      waiting.textContent = "The list of apps couldn't be loaded.";
    });
  }
  function plate(tile) {
    var p = make("span", "plate");
    p.setAttribute("aria-hidden", "true");
    var letter = make("span", "letter", (Array.from(tile.title.trim())[0] || "?").toUpperCase());
    if (tile.logo) {
      var img = make("img");
      img.alt = "";
      img.src = tile.logo;
      img.addEventListener("error", function () { p.textContent = ""; p.appendChild(letter); });
      p.appendChild(img);
    } else {
      p.appendChild(letter);
    }
    return p;
  }

  // The account menu's parts, made once; showName and drawApps fill them in.
  function drawAccountMenu() {
    menuSignedIn = make("div", "muted", "Signed in as");
    menuName = make("div", "name");
    menuHere = make("a", "wide primary", "Sign in here with Kolibri");
    menuHere.hidden = true;
    var appsHeading = make("h3", null, "Apps that sign in with Kolibri");
    menuApps = make("div");
    menuOut = make("button", "wide plain", "Sign out");
    menuOut.type = "button";
    menuOut.addEventListener("click", signOutEverywhere);
    var settingsHeading = make("h3", null, "Settings for this device");
    menuSettings = make("div");
    [menuSignedIn, menuName, menuHere, appsHeading, menuApps, menuOut, settingsHeading, menuSettings].forEach(function (e) {
      accountMenu.appendChild(e);
    });
  }

  // Settings for this device: kept in the browser, read by the home page and this toolbar.
  function drawSettings() {
    if (!menuSettings || accountMenu.hidden) return;
    var s = FayaTiles.settings;
    menuSettings.textContent = "";
    var choose = function (label, id, options, value, change) {
      var row = make("div", "setting");
      var l = make("label", null, label);
      l.htmlFor = id;
      var select = make("select");
      select.id = id;
      options.forEach(function (o) {
        var option = make("option", null, o[1]);
        option.value = o[0];
        if (o[0] === value) option.selected = true;
        select.appendChild(option);
      });
      select.addEventListener("change", function () { change(select.value); });
      row.appendChild(l);
      row.appendChild(select);
      menuSettings.appendChild(row);
      return select;
    };
    choose("Theme", "bt-theme", [["auto", "Like the device"], ["light", "Light"], ["dark", "Dark"]], s.theme(), s.setTheme);
    var langs = choose("Languages of content", "bt-langs", [["", "All languages"]], "", function (v) { s.setLangs(v ? [v] : []); });
    choose("Tiles", "bt-tiles", [["auto", "Fit the screen"], ["full", "With descriptions"], ["names", "Names only"]], s.tiles(), s.setTiles);
    FayaTiles.load().then(function (got) {
      var chosen = s.langs();
      got.langs.concat(chosen.filter(function (l) { return got.langs.indexOf(l) < 0; })).forEach(function (code) {
        var option = make("option", null, code);
        option.value = code;
        if (chosen.length === 1 && chosen[0] === code) option.selected = true;
        langs.appendChild(option);
        FayaTiles.langName(code).then(function (name) { option.textContent = name; });
      });
      if (chosen.length > 1) {
        var several = make("option", null, chosen.length + " languages");
        several.value = chosen.join(",");
        several.selected = true;
        langs.appendChild(several);
      }
    }, function () { /* no menu: languages stay at All */ });
  }

  // The box's apps that people sign in to with Kolibri, and whether they're signed in to each, with
  // a link to sign in if not. The box lists them, and how they sign in, in
  // /faya-spot/sign-in-with-kolibri.json (88-sign-in-with-kolibri.sh); Kolibri itself comes first.
  var signIns = null, signInsAsked = null;
  function loadSignIns(done) { // done(null) if the list didn't load
    signInsAsked = signInsAsked || window.fetch("/faya-spot/sign-in-with-kolibri.json", { credentials: "same-origin" })
      .then(function (r) {
        if (r.status === 404) return []; // no app signs in with Kolibri
        if (!r.ok) throw new Error("no list");
        return r.json();
      })
      .then(function (list) {
        signIns = (Array.isArray(list) ? list : []).filter(function (app) { return app && app.path && app.name; });
      }, function () { signInsAsked = null; }); // asks again next time
    signInsAsked.then(function () { done(signIns); });
  }
  function showApps() {
    if (signIns === null) loadSignIns(drawApps);
    drawApps();
  }
  function drawApps() {
    menuApps.textContent = "";
    [{ path: "kolibri", name: "Kolibri", kind: "kolibri", signIn: KOLIBRI + "/auth/" }].concat(signIns || []).forEach(function (app) {
      if (!app || !app.path || !app.name) return;
      var row = make("div", "row");
      var link = make("a", null, app.name);
      link.href = "/" + app.path + "/";
      if (area === "/" + app.path) link.setAttribute("aria-current", "page");
      row.appendChild(link);
      var status = make("span", "status");
      row.appendChild(status);
      signedInTo(app.path, app.kind, function (yes) {
        if (yes === true) {
          status.className = "ok";
          status.textContent = "\u2713 Signed in";
        } else if (yes === false && app.signIn) {
          var go = make("a", null, "Sign in");
          go.href = app.signIn;
          go.setAttribute("aria-label", "Sign in to " + app.name);
          status.appendChild(go);
        }
      });
      menuApps.appendChild(row);
    });
  }
  // done(true) if someone is signed in to the app, false if not, null if we can't tell.
  function signedInTo(path, kind, done) {
    var answer = function (r) { done(r.type === "opaqueredirect" || r.status === 401 || r.status === 302 ? false : r.ok ? true : null); };
    var fail = function () { done(null); };
    if (kind === "kolibri") {
      done(lastPerson ? !!lastPerson.id : null);
    } else if (kind === "calibre-web") {
      window.fetch("/" + path + "/me", { method: "HEAD", credentials: "same-origin", redirect: "manual", cache: "no-store" }).then(answer, fail);
    } else if (kind === "nextcloud") {
      window.fetch("/" + path + "/ocs/v2.php/cloud/user?format=json", {
        credentials: "same-origin", redirect: "manual", cache: "no-store", headers: { "OCS-APIRequest": "true" }
      }).then(answer, fail);
    } else {
      done(null);
    }
  }

  // This program's "Sign in with Kolibri" address, if it has one: a link on the page, Nextcloud's
  // sign-in choices, or Calibre-Web's (when its page links to its own sign-in page).
  function kolibriSignIn() {
    var links = document.querySelectorAll("a[href]");
    for (var i = 0; i < links.length; i++) {
      if (/\/login\/oidc(\?|$)|\/user_oidc\/login\//.test(links[i].getAttribute("href"))) return links[i].href;
    }
    var choices = document.getElementById("initial-state-core-alternativeLogins");
    if (choices) {
      try {
        var list = JSON.parse(window.atob(choices.value));
        for (var j = 0; j < list.length; j++) {
          if (/kolibri/i.test(list[j].name) && list[j].href) return list[j].href;
        }
      } catch (e) { /* not what we expect */ }
    }
    for (var k = 0; k < links.length; k++) {
      var href = links[k].getAttribute("href").split("?")[0];
      if (href === area + "/login" && document.getElementById("top_user")) { // Calibre-Web, browsing unsigned
        return area + "/login/oidc?next=" + encodeURIComponent(window.location.pathname + window.location.search);
      }
    }
    return "";
  }

  // Show who is signed in: the program's own account (with Kolibri's full name when it's the same
  // person, since Calibre-Web only knows usernames), or else Kolibri's.
  function showName(prog, person) {
    var kolibriName = person && person.id ? person.full_name || person.username : "";
    var same = prog && prog.user && person && person.id && person.username &&
      String(prog.user).toLowerCase() === String(person.username).toLowerCase();
    var name = prog && prog.name ? (same ? kolibriName : prog.name) : kolibriName;
    nobody = !name;
    account.classList.toggle("signed-in", !nobody);
    var onlyKolibri = !prog && !onKolibri && !onHome;
    var here = nobody ? (onKolibri ? "" : kolibriSignIn()) : onlyKolibri ? kolibriSignIn() : "";
    if (here) menuHere.href = here;
    menuHere.hidden = !here;
    menuSignedIn.hidden = nobody;
    menuName.hidden = nobody;
    menuOut.hidden = nobody;
    if (nobody) {
      accountName.textContent = "Sign in";
      accountInitial.textContent = "";
      account.setAttribute("aria-label", "Account: not signed in");
    } else {
      accountInitial.textContent = (Array.from(name.trim())[0] || "?").toUpperCase();
      var first = Array.from(name.trim().split(/\s+/)[0] || name);
      accountName.textContent = first.length > FIRST_NAME_MAX ? first.slice(0, FIRST_NAME_MAX - 1).join("") + "\u2026" : first.join("");
      account.setAttribute("aria-label", "Account: " + (onlyKolibri ? "signed in to Kolibri as " : "signed in as ") + name);
      menuSignedIn.textContent = onlyKolibri ? "Signed in to Kolibri as" : "Signed in as";
      menuName.textContent = name;
    }
    narrow();
    if (!accountMenu.hidden) drawApps();
  }

  // Sign out of Kolibri and the programs that sign in with it. If the page's own program shows its
  // sign-out address, that comes last, and ends on its sign-in page. A program that doesn't answer in a
  // few seconds isn't waited for: refresh() signs it out from the next page.
  function signOutEverywhere() {
    var prog = onKolibri || onHome ? null : program();
    var left = 1, gone = false;
    var leave = function () {
      if (gone) return;
      gone = true;
      if (prog && prog.signOut) {
        forget(area);
        window.location.href = prog.signOut;
      } else {
        window.location.reload();
      }
    };
    var one = function () { left -= 1; if (!left) leave(); };
    signingOut = true;
    window.setTimeout(leave, 5000);
    loadSignIns(function (apps) {
      (apps || []).forEach(function (app) {
        if (prog && prog.signOut && area === "/" + app.path) return;
        left += 1;
        signOutOf(app, one);
      });
      kolibri("sign-out", false, one);
    });
  }
  // Sign out of a program without its own sign-out link, and without following it on to Kolibri's
  // sign-out (which would sign out whoever is there now). done(true) if nobody is signed in to it now;
  // if it can't tell, its note stays, so refresh() tries again.
  function signOutOf(app, done) {
    var end = function (out) {
      if (out) forget("/" + app.path);
      done(out);
    };
    var get = function (address) {
      return window.fetch("/" + app.path + address, { credentials: "same-origin", redirect: "manual", cache: "no-store" });
    };
    var ended = function (r) { end(r.ok || r.type === "opaqueredirect"); };
    var fail = function () { end(false); };
    signedInTo(app.path, app.kind, function (yes) {
      if (yes !== true) {
        end(yes === false);
      } else if (app.kind === "calibre-web") {
        get("/logout").then(ended, fail);
      } else if (app.kind === "nextcloud") { // it wants its own token
        get("/csrftoken").then(function (r) { return r.json(); }).then(function (got) {
          return get("/logout?requesttoken=" + encodeURIComponent(got.token));
        }).then(ended, fail);
      } else {
        end(false);
      }
    });
  }

  // What Kolibri said when the program's current sign-in was first seen, per program on this device. In a
  // cookie, like the sign-ins themselves: Nextcloud has the browser clear the box's local storage whenever
  // someone signs out of it, and without this note the next person could stay in the last one's account.
  function key(of) { return "box-toolbar-sign-in-" + encodeURIComponent(of.slice(1)); }
  function remembered(of) {
    var found = document.cookie.split("; ").filter(function (c) { return c.indexOf(key(of) + "=") === 0; })[0];
    try { return found ? JSON.parse(decodeURIComponent(found.slice(key(of).length + 1))) : null; } catch (e) { return null; }
  }
  function remember(value) {
    document.cookie = key(area) + "=" + encodeURIComponent(JSON.stringify(value)) + "; path=/; max-age=31536000; samesite=lax";
  }
  function forget(of) {
    document.cookie = key(of) + "=; path=/; max-age=0; samesite=lax";
  }

  var signingOut = false;
  function refresh() {
    if (signingOut || !host) return;
    var prog = onKolibri || onHome ? null : program();
    kolibri("who", false, function (person) {
      lastPerson = person;
      showName(prog, person);
      if (person === null || signingOut) return; // we can't tell
      signOutOthers(prog, person);
      if (onKolibri || onHome) return;
      if (!prog || !prog.user) { unnamed(person); return; }
      var seen = remembered(area);
      if (!seen || (seen.user && seen.user !== prog.user)) {
        remember({ user: prog.user, kolibri: person.id });
      } else if (seen.kolibri !== person.id && prog.signOut) {
        // Someone else is signed in to Kolibri now, or nobody: sign this program out too, without
        // following its own sign-out on to Kolibri (which would sign out the new person).
        signingOut = true;
        forget(area);
        var reload = function () { window.location.reload(); };
        window.fetch(prog.signOut, { credentials: "same-origin", redirect: "manual" }).then(reload, reload);
      } else if (!seen.user) {
        remember({ user: prog.user, kolibri: seen.kolibri });
      }
    });
  }

  // The programs whose sign-in came from someone who isn't signed in to Kolibri any more: sign out of
  // them from whichever page is open, so the next person never finds them signed in. Sign-ins made while
  // nobody was signed in to Kolibri (an admin's, with a program's own password) are left alone.
  var tidying = false;
  function signOutOthers(prog, person) {
    if (tidying || document.cookie.indexOf("box-toolbar-sign-in-") < 0) return;
    tidying = true;
    loadSignIns(function (apps) {
      var left = 1;
      var one = function () { left -= 1; if (!left) tidying = false; };
      (apps || []).forEach(function (app) {
        var here = area === "/" + app.path;
        var seen = remembered("/" + app.path);
        if (!seen || !seen.kolibri || seen.kolibri === person.id || (here && prog && prog.user)) return;
        left += 1;
        signOutOf(app, function (out) {
          one();
          if (here && out && !signingOut) { signingOut = true; window.location.reload(); }
        });
      });
      one();
    });
  }

  // A page that doesn't say who is signed in (Calibre-Web's reading and listening pages, or a sign-in
  // page): ask the program whether anyone is, and keep or start its note if so.
  function unnamed(person) {
    loadSignIns(function (apps) {
      if (!apps) return;
      var app = apps.filter(function (a) { return area === "/" + a.path; })[0];
      if (!app) { forget(area); return; }
      signedInTo(app.path, app.kind, function (yes) {
        if (yes === false) forget(area);
        else if (yes === true && !remembered(area)) remember({ user: "", kolibri: person.id });
      });
    });
  }

  // While someone uses the page, tell Kolibri now and then, so its sign-in doesn't time out.
  var lastActive = 0;
  function active() {
    if (onKolibri) return; // Kolibri's own pages tell it
    var now = Date.now();
    if (now - lastActive < 120000) return;
    lastActive = now;
    kolibri("who", true);
  }

  // On a program's sign-in page (Calibre-Web's, Nextcloud's), Kolibri comes first: a "Sign in with
  // Kolibri" button for learners and teachers, and the name and password form folded away under
  // "Sign in as an admin". It opens by itself after an admin's try, so they can see what went wrong.
  function css(el, props) {
    for (var k in props) el.style.setProperty(k, props[k], "important");
  }
  function focusRing(el) {
    var on = function () { css(el, { outline: "3px solid #000000", "box-shadow": "0 0 0 6px #ffffff" }); };
    var off = function () { el.style.removeProperty("outline"); el.style.removeProperty("box-shadow"); };
    el.addEventListener("focus", on);
    el.addEventListener("blur", off);
    el.addEventListener("mouseenter", on);
    el.addEventListener("mouseleave", function () { if (document.activeElement !== el) off(); });
  }
  var adminKey = "box-toolbar-admin-sign-in:" + area;
  function kolibriFirst() {
    if (onKolibri || onHome || document.getElementById("faya-spot-sign-in")) return;
    var password = document.querySelector("input[type=password]");
    var form = password && password.form;
    if (!form) return;
    var signIn = "", box, hide = [], drop = [], heading = "";
    var wrapper = form.closest(".login-box__wrapper"); // Nextcloud
    if (wrapper) {
      var alt = document.querySelector('.login-box__alternative-logins a[href*="/user_oidc/login/"]');
      if (!alt) return;
      signIn = alt.href;
      box = wrapper;
      drop = [alt.closest(".login-box__alternative-logins")];
      var h = form.querySelector(".login-form__headline");
      heading = h ? h.textContent.trim() : "";
      drop.push(h); // the panel shows it
    } else {
      var cw = document.getElementById("oidc_login"); // Calibre-Web
      if (!cw || !form.contains(cw)) return;
      signIn = cw.href;
      box = form;
      drop = [cw];
    }
    hide = [box];
    var panel = document.createElement("div");
    panel.id = "faya-spot-sign-in";
    css(panel, { margin: "0 0 16px", "text-align": "center", font: "400 16px/1.4 " + FONT, color: "inherit" });
    if (heading) {
      var title = document.createElement("h2");
      title.textContent = heading;
      css(title, { margin: "0 0 12px", font: "700 22px/1.3 " + FONT, color: "inherit" });
      panel.appendChild(title);
    }
    var button = document.createElement("a");
    button.href = signIn;
    button.textContent = "Sign in with Kolibri";
    css(button, {
      display: "block", padding: "12px 16px", "border-radius": "8px", background: ACCENT, color: "#ffffff",
      font: "600 17px/1.2 " + FONT, "text-decoration": "none", "text-align": "center"
    });
    focusRing(button);
    panel.appendChild(button);
    var admin = document.createElement("button");
    admin.type = "button";
    admin.textContent = "Sign in as an admin";
    admin.setAttribute("aria-expanded", "false");
    css(admin, {
      margin: "14px 0 0", padding: "4px", border: "0", background: "transparent", color: "inherit",
      font: "400 14px/1.4 " + FONT, "text-decoration": "underline", cursor: "pointer"
    });
    focusRing(admin);
    panel.appendChild(admin);
    // For anyone who opened the admin sign-in by mistake: only there while it's open.
    var who = document.createElement("p");
    who.textContent = "Learners and teachers: sign in with your Kolibri account.";
    css(who, { margin: "10px 0 0", color: "inherit" });
    panel.appendChild(who);
    var open = function (show, focus) {
      hide.forEach(function (el) { css(el, { display: show ? "" : "none" }); if (show) el.style.removeProperty("display"); });
      admin.setAttribute("aria-expanded", show ? "true" : "false");
      css(who, { display: show ? "block" : "none" });
      admin.textContent = show ? "Hide the admin sign-in" : "Sign in as an admin";
      if (show && focus) { var first = box.querySelector("input[type=text], input[type=email], input:not([type])"); if (first) first.focus(); }
    };
    admin.addEventListener("click", function () {
      var show = admin.getAttribute("aria-expanded") !== "true";
      try { if (show) window.sessionStorage.setItem(adminKey, "1"); else window.sessionStorage.removeItem(adminKey); } catch (e) { /* private mode */ }
      open(show, true);
    });
    drop.forEach(function (el) { if (el) css(el, { display: "none" }); });
    box.parentNode.insertBefore(panel, box);
    var wanted = /[?&]direct=1/.test(window.location.search) ||
      document.querySelector(".alert-danger, #flash_danger") !== null;
    try { wanted = wanted || window.sessionStorage.getItem(adminKey) === "1"; } catch (e) { /* private mode */ }
    open(wanted, false);
  }
  function forgetAdmin() {
    try { window.sessionStorage.removeItem(adminKey); } catch (e) { /* private mode */ }
  }

  // AWStats opens in its view without frames (85-box-toolbar.sh), where its menu is a few lines at the top.
  // On wide screens, bring back the sidebar it has with frames: AWStats' own menu, asked for on its own,
  // with links that open in this page. In narrow windows, or if it doesn't come, the menu
  // at the top stays. (Phones show AWStats like a wide page, so they get the sidebar.)
  function awstatsSidebar() {
    if (area !== "/awstats" && area !== "/awstats.pl") return;
    if (!window.fetch || !window.DOMParser || !window.URLSearchParams) return;
    var here = new URLSearchParams(window.location.search);
    var onMain = !here.get("output") || here.get("output") === "main";
    ["output", "framename", "update"].forEach(function (k) { here.delete(k); });
    here.set("framename", "mainleft");
    window.fetch("/awstats/awstats.pl?" + here).then(function (r) {
      if (!r.ok) throw new Error("no menu");
      return r.text();
    }).then(function (html) {
      var tables = new DOMParser().parseFromString(html, "text/html").querySelectorAll("body > table");
      if (tables.length < 2) return;
      var side = document.createElement("nav");
      side.id = "faya-awstats-menu";
      side.setAttribute("aria-label", "Statistics");
      tables.forEach(function (table) { side.appendChild(document.importNode(table, true)); });
      side.querySelectorAll("a[target=mainright]").forEach(function (a) {
        var url = new URL(a.getAttribute("href"), window.location.origin + "/awstats/");
        url.searchParams.delete("framename");
        a.removeAttribute("target");
        a.href = onMain && url.hash && !url.searchParams.get("output") ? url.hash : url.href;
      });
      // The menu at the top, and the link that closes a list's own window, which it no longer has.
      document.querySelectorAll("body > table").forEach(function (table) {
        if (table.querySelector("td.awsm, a[href^='javascript:parent.window.close']")) table.className += " faya-awstats-top";
      });
      var style = document.createElement("style");
      if (NONCE) style.nonce = NONCE;
      style.textContent = "#faya-awstats-menu { display: none; } html { scroll-padding-top: 48px; }" +
        "@media screen and (min-width: 800px) { body { padding-left: 248px; } .faya-awstats-top { display: none; }" +
        "#faya-awstats-menu { display: block; position: fixed; top: 0; bottom: 0; left: 0; width: 240px; padding: 8px;" +
        " box-sizing: border-box; overflow: auto; background: #fff; border-right: 1px solid #ccccdd; } }";
      document.head.appendChild(style);
      document.body.insertBefore(side, document.body.firstChild);
    }).catch(function () { /* the menu at the top stays */ });
  }

  function start() {
    draw();
    awstatsSidebar();
    if (program()) { forgetAdmin(); return; }
    kolibriFirst();
    // Nextcloud draws its sign-in page after loading: watch for it for a little while.
    if (window.MutationObserver && document.body && !onKolibri && !onHome) {
      var waiting = false;
      var watch = new MutationObserver(function () {
        if (waiting) return;
        waiting = true;
        window.requestAnimationFrame(function () { waiting = false; kolibriFirst(); });
      });
      watch.observe(document.body, { childList: true, subtree: true });
      window.setTimeout(function () { watch.disconnect(); }, 20000);
    }
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", start);
  } else {
    start();
  }
  ["pointerdown", "keydown", "scroll", "touchstart"].forEach(function (type) {
    window.addEventListener(type, active, { passive: true, capture: true });
  });
  document.addEventListener("visibilitychange", function () { if (!document.hidden) refresh(); });
  window.addEventListener("focus", refresh);
  window.setInterval(function () { if (!document.hidden) refresh(); }, 60000);
})();
