// faya-spot (github.com/togetherings-org/faya-spot): the Home button (#13).
// nginx adds this script to every page the box serves (steps/85-home-button.sh). It draws a small
// tab at the top centre that goes back to the home page, named by FAYA_HOME_BUTTON_NAME. It stays off the home page itself
// and out of frames (Kolibri shows lessons and games in frames), and is styled from here, so it
// works within each app's own security rules.
//
// When someone is signed in, the tab also shows their first name (what comes before a space, cut off
// if long), or only its first letter in a circle where FAYA_HOME_BUTTON_NAMES says "initial", with a
// menu that shows the whole name and signs out of the program and Kolibri together. On the home
// page itself, only the name shows, at the top right. Where the tab sits on each app's pages is set
// by FAYA_HOME_BUTTON_POSITIONS; on narrow screens it shows only the house and the initial. People sign in to the box's programs with Kolibri (togetherings-org/plans#25),
// but each program keeps its own sign-in, so the tab also keeps them in step with Kolibri: when the
// person signed in to Kolibri changes (someone else signs in, they sign out, or Kolibri's sign-in
// times out after a while unused), it signs the page's program out too. While someone uses any
// program, it tells Kolibri, so Kolibri's sign-in doesn't time out under them. Kolibri's side is in
// files/faya_spot_home/urls.py; without it, the tab only shows the program's own name.
(function () {
  "use strict";
  var LABEL = "Faya Home"; // the recipe writes FAYA_HOME_BUTTON_NAME here
  var POSITIONS = {}; // the recipe writes FAYA_HOME_BUTTON_POSITIONS here, as {"nextcloud": "right:20%"}
  var NAMES = {}; // the recipe writes FAYA_HOME_BUTTON_NAMES here, as {"nextcloud": "initial"}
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

  var tab, label, nameButton, nameText, nameWord, nameWordText, menu, menuSignedIn, menuName, menuWhere, menuHere, menuOut;

  function draw() {
    if (!document.body || document.getElementById("faya-spot-home")) return;
    tab = document.createElement("div");
    tab.id = "faya-spot-home";
    css(tab, {
      position: "fixed", top: "0", "z-index": "2147483000",
      display: "flex", "align-items": "stretch", margin: "0", padding: "0",
      "border-radius": "0 0 12px 12px", background: BLUE, color: "#ffffff",
      font: "600 14px/1.2 " + FONT,
      "box-shadow": "0 1px 4px rgba(0, 0, 0, 0.3)", opacity: "0.92"
    });
    place();
    tab.addEventListener("mouseenter", function () { css(tab, { opacity: "1" }); });
    tab.addEventListener("mouseleave", function () { css(tab, { opacity: "0.92" }); });

    if (onHome) {
      // Home already: no link, only the signed-in circle (when someone is), at the top right.
      css(tab, { display: "none" });
      document.body.appendChild(tab);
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
    tab.appendChild(link);
    document.body.appendChild(tab);
    narrow();
    if (window.matchMedia && !onHome) {
      var media = window.matchMedia("(max-width: 480px)");
      if (media.addEventListener) media.addEventListener("change", narrow);
    }
    refresh();
  }

  // Where the tab sits: FAYA_HOME_BUTTON_POSITIONS for this app ("left:N" or "right:N", in % or
  // px), or the centre; on the home page, the top right.
  function place() {
    var where = onHome ? "right:12px" : POSITIONS[area.slice(1)] || "";
    var m = /^(left|right):(\d+(?:\.\d+)?(?:%|px))$/.exec(where);
    if (m) {
      css(tab, { left: m[1] === "left" ? m[2] : "auto", right: m[1] === "right" ? m[2] : "auto", transform: "none" });
    } else {
      css(tab, { left: "50%", right: "auto", transform: "translateX(-50%)" });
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
      css(nameText, { display: initial ? "flex" : "none" });
      css(nameWord, { display: initial ? "none" : "flex" });
    }
  }

  function focusRing(el) {
    el.addEventListener("focus", function () { css(el, { outline: "3px solid #f9ab00" }); css(tab, { opacity: "1" }); });
    el.addEventListener("blur", function () { el.style.removeProperty("outline"); });
  }

  // The name part of the tab, and its menu, made the first time someone is signed in.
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
    tab.appendChild(nameButton);

    menu = document.createElement("div");
    menu.setAttribute("role", "menu");
    css(menu, {
      display: "none", position: "absolute", top: "100%", right: "0", "margin-top": "4px", "min-width": "12em",
      padding: "10px 12px", background: "#ffffff", color: "#202124", "border-radius": "8px",
      "box-shadow": "0 2px 10px rgba(0, 0, 0, 0.3)", "text-align": "left", font: "400 14px/1.4 " + FONT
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
      background: BLUE, color: "#ffffff", font: "600 14px/1.2 " + FONT, "text-decoration": "none"
    });
    menu.appendChild(signedIn);
    menu.appendChild(menuName);
    menu.appendChild(menuWhere);
    menu.appendChild(menuHere);
    menu.appendChild(out);
    menu.addEventListener("click", function (event) { event.stopPropagation(); });
    tab.appendChild(menu);
    document.addEventListener("click", function () { showMenu(false); });
    document.addEventListener("keydown", function (event) {
      if (event.key === "Escape" && menu.style.display !== "none") { showMenu(false); nameButton.focus(); }
    });
  }

  function showMenu(open) {
    if (!menu) return;
    css(menu, { display: open ? "block" : "none" });
    nameButton.setAttribute("aria-expanded", open ? "true" : "false");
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
    if (!name) {
      if (nameButton) { css(nameButton, { display: "none" }); showMenu(false); }
      if (onHome) css(tab, { display: "none" });
      return;
    }
    drawName();
    css(nameButton, { display: "flex" });
    if (onHome) css(tab, { display: "flex" });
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
    css(menuHere, { display: here ? "block" : "none" });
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
  var key = "faya-spot-sign-in:" + area;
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
    if (signingOut || !tab) return;
    var prog = onKolibri || onHome ? null : program();
    kolibri("who", false, function (person) {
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

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", draw);
  } else {
    draw();
  }
  ["pointerdown", "keydown", "scroll", "touchstart"].forEach(function (type) {
    window.addEventListener(type, active, { passive: true, capture: true });
  });
  document.addEventListener("visibilitychange", function () { if (!document.hidden) refresh(); });
  window.addEventListener("focus", refresh);
  window.setInterval(function () { if (!document.hidden) refresh(); }, 60000);
})();
