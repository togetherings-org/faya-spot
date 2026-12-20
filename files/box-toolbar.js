// faya-spot (github.com/togetherings-org/faya-spot): the box toolbar (#13).
// nginx adds this script to every page the box serves (steps/85-box-toolbar.sh). It draws a small
// toolbar at the top of each app's pages, which ties the box's apps together. It stays out of frames
// (Kolibri shows lessons and games in frames), and is styled from here, so it works within each
// app's own security rules.
//
// - A link back to the home page, named by FAYA_BOX_TOOLBAR_HOME_NAME (not on the home page itself).
// - The account menu: who is signed in, by their first name (what comes before a space, cut off if
//   long), or only its initial in a circle where FAYA_BOX_TOOLBAR_NAMES says "initial" and on phones.
//   It shows the whole name, which of the box's apps that sign in with Kolibri they're signed in to
//   (with a link to sign in to the others), and Sign out, which signs out of the app and Kolibri
//   together. With nobody signed in, an arrow opens it. On the home page, only this shows.
// - On Calibre-Web's and Nextcloud's sign-in pages, "Sign in with Kolibri" comes first, and the name
//   and password form folds away for admins.
// Where the toolbar sits on each app's pages is set by FAYA_BOX_TOOLBAR_POSITIONS.
//
// People sign in to the box's apps with Kolibri (togetherings-org/plans#25), but each app keeps its
// own sign-in, so the toolbar also keeps them in step with Kolibri: when the person signed in to
// Kolibri changes (someone else signs in, they sign out, or Kolibri's sign-in times out after a while
// unused), it signs the page's app out too. While someone uses any app, it tells Kolibri, so
// Kolibri's sign-in doesn't time out under them. Kolibri's side is in files/faya_spot_home/urls.py;
// without it, the toolbar only shows the app's own name.
(function () {
  "use strict";
  var LABEL = "Faya Home"; // the recipe writes FAYA_BOX_TOOLBAR_HOME_NAME here
  var POSITIONS = {}; // the recipe writes FAYA_BOX_TOOLBAR_POSITIONS here, as {"nextcloud": "right:20%"}
  var NAMES = {}; // the recipe writes FAYA_BOX_TOOLBAR_NAMES here, as {"nextcloud": "initial"}
  var FIRST_NAME_MAX = 12; // characters of the first name before it's cut off
  var KOLIBRI = "/kolibri";
  var BLUE = "#174ea6";
  var FONT = "system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif";
  if (window.top !== window.self) return;
  var path = window.location.pathname;
  var onHome = path === "/" || path === "/home" || path.indexOf("/home/") === 0;
  var onKolibri = path === KOLIBRI || path.indexOf(KOLIBRI + "/") === 0;
  var area = "/" + (path.split("/")[1] || "");

  function css(el, props) {
    for (var k in props) el.style.setProperty(k, props[k], "important");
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

  var bar, label, nameButton, nameText, nameWord, nameWordText, nameNone, menu, menuSignedIn, menuName, menuWhere, menuHere, menuApps, menuOut;
  var nobody = false; // nobody signed in: the account menu only lists the apps
  var lastPerson = null; // Kolibri's last answer

  function draw() {
    if (!document.body || document.getElementById("box-toolbar")) return;
    bar = document.createElement("div");
    bar.id = "box-toolbar";
    css(bar, {
      position: "fixed", top: "0", "z-index": "2147483000",
      display: "flex", "align-items": "stretch", margin: "0", padding: "0",
      "border-radius": "0 0 12px 12px", background: BLUE, color: "#ffffff",
      font: "600 14px/1.2 " + FONT,
      "box-shadow": "0 1px 4px rgba(0, 0, 0, 0.3)", opacity: "0.92"
    });
    place();
    bar.addEventListener("mouseenter", function () { css(bar, { opacity: "1" }); });
    bar.addEventListener("mouseleave", function () { css(bar, { opacity: "0.92" }); });

    if (onHome) {
      // Home already: no link, only the signed-in circle (when someone is), at the top right.
      css(bar, { display: "none" });
      document.body.appendChild(bar);
      refresh();
      return;
    }
    var link = document.createElement("a");
    link.href = "/home/";
    link.setAttribute("aria-label", LABEL + " (home page)");
    link.innerHTML =
      '<svg aria-hidden="true" focusable="false" viewBox="0 0 24 24" width="14" height="14" fill="none" ' +
      'stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round">' +
      '<path d="M3 11l9-8 9 8"/><path d="M5 10v10h14V10"/></svg><span></span>';
    link.lastChild.textContent = LABEL;
    label = link.lastChild;
    css(link, {
      display: "flex", "align-items": "center", gap: "5px", padding: "3px 14px 5px", margin: "0",
      color: "#ffffff", font: "inherit", "text-decoration": "none", "border-radius": "0 0 12px 12px"
    });
    focusRing(link);
    bar.appendChild(link);
    document.body.appendChild(bar);
    narrow();
    if (window.matchMedia && !onHome) {
      var media = window.matchMedia("(max-width: 480px)");
      if (media.addEventListener) media.addEventListener("change", narrow);
    }
    refresh();
  }

  // Where the toolbar sits: FAYA_BOX_TOOLBAR_POSITIONS for this app ("left:N" or "right:N", in % or
  // px), or the centre; on the home page, the top right.
  function place() {
    var where = onHome ? "right:12px" : POSITIONS[area.slice(1)] || "";
    var m = /^(left|right):(\d+(?:\.\d+)?(?:%|px))$/.exec(where);
    if (m) {
      css(bar, { left: m[1] === "left" ? m[2] : "auto", right: m[1] === "right" ? m[2] : "auto", transform: "none" });
    } else {
      css(bar, { left: "50%", right: "auto", transform: "translateX(-50%)" });
    }
  }

  // On narrow screens (phones), only the house, and the initial instead of the name.
  function small() {
    return !!(window.matchMedia && window.matchMedia("(max-width: 480px)").matches);
  }
  function narrow() {
    if (label) css(label, { display: small() ? "none" : "inline" });
    if (nameWord) {
      var initial = small() || NAMES[onHome ? "home" : area.slice(1)] === "initial";
      css(nameText, { display: !nobody && initial ? "flex" : "none" });
      css(nameWord, { display: !nobody && !initial ? "flex" : "none" });
      css(nameNone, { display: nobody ? "flex" : "none" });
    }
  }

  function focusRing(el) {
    el.addEventListener("focus", function () { css(el, { outline: "3px solid #f9ab00" }); css(bar, { opacity: "1" }); });
    el.addEventListener("blur", function () { el.style.removeProperty("outline"); });
  }

  // The account part of the toolbar, and its menu, made the first time someone is signed in.
  function drawName() {
    if (nameButton) return;
    nameButton = document.createElement("button");
    nameButton.type = "button";
    nameButton.setAttribute("aria-haspopup", "true");
    nameButton.setAttribute("aria-expanded", "false");
    nameText = document.createElement("span");
    nameText.setAttribute("aria-hidden", "true");
    nameButton.appendChild(nameText);
    nameWord = document.createElement("span");
    nameWord.setAttribute("aria-hidden", "true");
    nameWord.innerHTML =
      '<svg aria-hidden="true" focusable="false" viewBox="0 0 24 24" width="14" height="14" fill="none" ' +
      'stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round">' +
      '<circle cx="12" cy="8" r="4"/><path d="M4 21c0-4 4-6 8-6s8 2 8 6"/></svg><span></span>' +
      '<svg aria-hidden="true" focusable="false" viewBox="0 0 24 24" width="12" height="12" fill="none" ' +
      'stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M6 9l6 6 6-6"/></svg>';
    nameWordText = nameWord.childNodes[1];
    css(nameWord, { display: "none", "align-items": "center", gap: "5px", "white-space": "nowrap" });
    nameButton.appendChild(nameWord);
    // Nobody signed in: only an arrow, for the apps menu.
    nameNone = document.createElement("span");
    nameNone.setAttribute("aria-hidden", "true");
    nameNone.innerHTML =
      '<svg aria-hidden="true" focusable="false" viewBox="0 0 24 24" width="12" height="12" fill="none" ' +
      'stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M6 9l6 6 6-6"/></svg>';
    css(nameNone, { display: "none", "align-items": "center" });
    nameButton.appendChild(nameNone);
    css(nameButton, {
      display: "flex", "align-items": "center", "min-height": "100%", padding: "2px 10px 4px", margin: "0", border: "0",
      "border-left": onHome ? "0" : "1px solid rgba(255, 255, 255, 0.4)",
      "border-radius": onHome ? "0 0 12px 12px" : "0 0 12px 0",
      background: "transparent", color: "#ffffff", font: "inherit", cursor: "pointer"
    });
    css(nameText, {
      display: "flex", "align-items": "center", "justify-content": "center", width: "20px", height: "20px",
      "border-radius": "50%", background: "#ffffff", color: BLUE, font: "700 12px/1 " + FONT
    });
    focusRing(nameButton);
    nameButton.addEventListener("click", function (event) {
      event.stopPropagation();
      showMenu(menu.style.display === "none");
    });
    bar.appendChild(nameButton);

    menu = document.createElement("div");
    menu.setAttribute("role", "menu");
    css(menu, {
      display: "none", position: "absolute", top: "100%", right: "0", "margin-top": "4px", "min-width": "15em",
      padding: "10px 12px", background: "#ffffff", color: "#202124", "border-radius": "8px",
      "box-shadow": "0 2px 10px rgba(0, 0, 0, 0.3)", "text-align": "left", font: "400 14px/1.4 " + FONT,
      "max-height": "calc(100vh - 40px)", "overflow-y": "auto"
    });
    var signedIn = menuSignedIn = document.createElement("div");
    signedIn.textContent = "Signed in as";
    css(signedIn, { color: "#5f6368", "font-size": "13px" });
    menuName = document.createElement("div");
    css(menuName, { "font-weight": "600", "word-break": "break-word" });
    menuWhere = document.createElement("div");
    css(menuWhere, { color: "#5f6368", "font-size": "13px" });
    var out = document.createElement("button");
    out.type = "button";
    out.setAttribute("role", "menuitem");
    out.textContent = "Sign out";
    css(out, {
      display: "block", width: "100%", "margin-top": "10px", padding: "6px 10px", border: "0",
      "border-radius": "6px", background: BLUE, color: "#ffffff", font: "600 14px/1.2 " + FONT, cursor: "pointer"
    });
    out.addEventListener("click", signOutEverywhere);
    menuOut = out;
    // Signed in to Kolibri but not to this program: a link to sign in here with that account.
    menuHere = document.createElement("a");
    menuHere.setAttribute("role", "menuitem");
    menuHere.textContent = "Sign in here with Kolibri";
    css(menuHere, {
      display: "none", "margin-top": "10px", padding: "6px 10px", "border-radius": "6px", "text-align": "center",
      background: BLUE, color: "#ffffff", font: "600 14px/1.2 " + FONT, "text-decoration": "none", "white-space": "nowrap"
    });
    menuApps = document.createElement("div");
    css(menuApps, { display: "none" });
    menu.appendChild(signedIn);
    menu.appendChild(menuName);
    menu.appendChild(menuWhere);
    menu.appendChild(menuHere);
    menu.appendChild(menuApps);
    menu.appendChild(out);
    menu.addEventListener("click", function (event) { event.stopPropagation(); });
    bar.appendChild(menu);
    document.addEventListener("click", function () { showMenu(false); });
    document.addEventListener("keydown", function (event) {
      if (event.key === "Escape" && menu.style.display !== "none") { showMenu(false); nameButton.focus(); }
    });
  }

  function showMenu(open) {
    if (!menu) return;
    css(menu, { display: open ? "block" : "none" });
    nameButton.setAttribute("aria-expanded", open ? "true" : "false");
    if (open) showApps();
  }

  // The box's apps that people sign in to with Kolibri, and whether they're signed in to each, with
  // a link to sign in if not. The box lists them, and how they sign in, in
  // /faya-spot/sign-in-with-kolibri.json (88-sign-in-with-kolibri.sh); Kolibri itself comes first.
  var signIns = null;
  function showApps() {
    if (signIns === null) {
      signIns = [];
      window.fetch("/faya-spot/sign-in-with-kolibri.json", { credentials: "same-origin" })
        .then(function (r) { return r.ok ? r.json() : []; })
        .then(function (list) { signIns = Array.isArray(list) ? list : []; drawApps(); }, function () { drawApps(); });
    }
    drawApps();
  }
  function drawApps() {
    menuApps.textContent = "";
    css(menuApps, { display: "block", "margin-top": nobody ? "0" : "10px", "padding-top": nobody ? "0" : "8px",
      "border-top": nobody ? "0" : "1px solid #dadce0" });
    var heading = document.createElement("div");
    heading.textContent = "Apps";
    css(heading, { color: "#5f6368", "font-size": "13px", "margin-bottom": "2px" });
    menuApps.appendChild(heading);
    [{ path: "kolibri", name: "Kolibri", kind: "kolibri", signIn: KOLIBRI + "/auth/" }].concat(signIns || []).forEach(function (app) {
      if (!app || !app.path || !app.name) return;
      var row = document.createElement("div");
      css(row, { display: "flex", "align-items": "center", "justify-content": "space-between", gap: "12px", padding: "3px 0" });
      var link = document.createElement("a");
      link.setAttribute("role", "menuitem");
      link.href = "/" + app.path + "/";
      link.textContent = app.name;
      var here = area === "/" + app.path;
      if (here) link.setAttribute("aria-current", "page");
      css(link, { color: "#202124", "text-decoration": "none", "font-weight": here ? "700" : "400", "white-space": "nowrap" });
      focusRing(link);
      row.appendChild(link);
      var status = document.createElement("span");
      css(status, { "font-size": "13px", color: "#5f6368", "white-space": "nowrap" });
      row.appendChild(status);
      signedInTo(app.path, app.kind, function (yes) {
        if (yes === true) {
          status.textContent = "\u2713 Signed in";
          css(status, { color: "#137333" });
        } else if (yes === false && app.signIn) {
          var go = document.createElement("a");
          go.setAttribute("role", "menuitem");
          go.href = app.signIn;
          go.textContent = "Sign in";
          css(go, { color: BLUE, "font-weight": "600", "text-decoration": "underline" });
          focusRing(go);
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
    if (!name && onHome) {
      if (nameButton) { css(nameButton, { display: "none" }); showMenu(false); }
      if (onHome) css(bar, { display: "none" });
      return;
    }
    drawName();
    css(nameButton, { display: "flex" });
    nobody = !name;
    if (nobody) {
      // Nobody signed in: the arrow opens the account menu, with ways to sign in with Kolibri.
      narrow();
      nameButton.setAttribute("aria-label", "Account menu: not signed in");
      css(menuSignedIn, { display: "none" });
      css(menuName, { display: "none" });
      css(menuWhere, { display: "none" });
      css(menuOut, { display: "none" });
      var signInHere = onKolibri ? "" : kolibriSignIn();
      if (signInHere) menuHere.href = signInHere;
      css(menuHere, { display: signInHere ? "block" : "none", "margin-top": "0", "margin-bottom": "10px" });
      if (menu.style.display !== "none") drawApps();
      return;
    }
    css(menuSignedIn, { display: "block" });
    css(menuName, { display: "block" });
    css(menuWhere, { display: "block" });
    css(menuOut, { display: "block" });
    css(menuHere, { "margin-bottom": "0" });
    if (onHome) css(bar, { display: "flex" });
    nameText.textContent = (Array.from(name.trim())[0] || "?").toUpperCase();
    var first = Array.from(name.trim().split(/\s+/)[0] || name);
    nameWordText.textContent = first.length > FIRST_NAME_MAX ? first.slice(0, FIRST_NAME_MAX - 1).join("") + "\u2026" : first.join("");
    narrow();
    var onlyKolibri = !prog && !onKolibri && !onHome;
    nameButton.setAttribute("aria-label", (onlyKolibri ? "Signed in to Kolibri as " : "Signed in as ") + name);
    menuName.textContent = name;
    var here = onlyKolibri ? kolibriSignIn() : "";
    menuSignedIn.textContent = onlyKolibri ? "Signed in to Kolibri as" : "Signed in as";
    menuWhere.textContent = "";
    if (here) menuHere.href = here;
    css(menuHere, { display: here ? "block" : "none", "margin-top": "10px" });
    if (menu.style.display !== "none") drawApps();
    // Beside the sign-in link, Sign out is the second choice.
    css(menuOut, here ? { background: "transparent", color: BLUE, border: "1px solid " + BLUE } : { background: BLUE, color: "#ffffff", border: "0" });
  }

  // Sign out of Kolibri, then of the page's program, which ends on its own sign-in page.
  function signOutEverywhere() {
    var prog = onKolibri || onHome ? null : program();
    kolibri("sign-out", false, function () {
      forget();
      if (prog && prog.signOut) window.location.href = prog.signOut;
      else window.location.reload();
    });
  }

  // What Kolibri said when the program's current sign-in was first seen, per program on this device.
  var key = "box-toolbar-sign-in:" + area;
  function remembered() {
    try { return JSON.parse(window.localStorage.getItem(key) || "null"); } catch (e) { return null; }
  }
  function remember(value) {
    try { window.localStorage.setItem(key, JSON.stringify(value)); } catch (e) { /* private mode */ }
  }
  function forget() {
    try { window.localStorage.removeItem(key); } catch (e) { /* private mode */ }
  }

  var signingOut = false;
  function refresh() {
    if (signingOut || !bar) return;
    var prog = onKolibri || onHome ? null : program();
    kolibri("who", false, function (person) {
      lastPerson = person;
      showName(prog, person);
      if (onKolibri || onHome || person === null) return; // Kolibri itself, or we can't tell
      if (!prog || !prog.user) { forget(); return; }
      var seen = remembered();
      if (!seen || seen.user !== prog.user) {
        remember({ user: prog.user, kolibri: person.id });
      } else if (seen.kolibri !== person.id && prog.signOut) {
        // Someone else is signed in to Kolibri now, or nobody: sign this program out too, without
        // following its own sign-out on to Kolibri (which would sign out the new person).
        signingOut = true;
        forget();
        var reload = function () { window.location.reload(); };
        window.fetch(prog.signOut, { credentials: "same-origin", redirect: "manual" }).then(reload, reload);
      }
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
    var who = document.createElement("p");
    who.textContent = "Learners and teachers: sign in with your Kolibri account.";
    css(who, { margin: "0 0 12px", color: "inherit" });
    panel.appendChild(who);
    var button = document.createElement("a");
    button.href = signIn;
    button.textContent = "Sign in with Kolibri";
    css(button, {
      display: "block", padding: "12px 16px", "border-radius": "8px", background: BLUE, color: "#ffffff",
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
      font: "400 14px/1.4 " + FONT, "text-decoration": "underline", cursor: "pointer", opacity: "0.8"
    });
    focusRing(admin);
    panel.appendChild(admin);
    var open = function (show, focus) {
      hide.forEach(function (el) { css(el, { display: show ? "" : "none" }); if (show) el.style.removeProperty("display"); });
      admin.setAttribute("aria-expanded", show ? "true" : "false");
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

  function start() {
    draw();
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
