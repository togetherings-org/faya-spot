// faya-spot: the Admin Console's Passwords tab (#17). It runs inside IIAB's console, after the console's own
// script, and uses the sign-in the console already has: the name and password go encrypted to the console's
// own check, and the list comes back encrypted for this page only.
(function () {
  "use strict";
  var $ = function (id) { return document.getElementById(id); };
  var jq = window.jQuery;
  var auth = "/iiab-cmd-service/auth/";
  var state = "closed"; // or "loading" or "open"
  var turn = 0; // counts closings, so an answer that comes after one isn't shown
  var closing;

  // The tab and its link, beside the console's Utilities.
  var tab = jq('<li><a href="#Passwords" call-after="fayaPasswords">Passwords</a></li>');
  jq('#iiab-top-nav a[href="#Util"]').parent().after(tab);
  jq("#Util").after('<div class="tab-pane" id="Passwords"></div>');

  function shown(el, yes) { el.style.display = yes ? "" : "none"; }

  function say(text, bad) {
    $("passwordsMessage").textContent = text;
    $("passwordsMessage").className = bad ? "text-danger" : "";
  }

  function make(tag, text, className) {
    var el = document.createElement(tag);
    if (text) el.textContent = text;
    if (className) el.className = className;
    if (tag === "button") {
      el.type = "button";
      el.style.marginRight = "6px";
    }
    return el;
  }

  // Browsers keep the newer way to copy for https pages, so on plain http this uses the older one.
  function copy(text, button) {
    var done = function (ok) {
      button.textContent = ok ? "Copied" : "Couldn't copy";
      window.setTimeout(function () { button.textContent = "Copy"; }, 2000);
    };
    if (window.isSecureContext && navigator.clipboard) {
      navigator.clipboard.writeText(text).then(function () { done(true); }, function () { done(false); });
      return;
    }
    var area = document.createElement("textarea");
    area.value = text;
    area.setAttribute("readonly", "");
    area.style.cssText = "position:fixed;top:0;left:0;opacity:0";
    document.body.appendChild(area);
    area.select();
    area.setSelectionRange(0, text.length);
    var ok = false;
    try { ok = document.execCommand("copy"); } catch (e) { /* not allowed */ }
    document.body.removeChild(area);
    button.focus();
    done(ok);
  }

  // The button that resets an app's password: it asks first, then shows the app again with the new one.
  function resetter(app, li) {
    var button = make("button", "Reset password", "btn btn-default");
    button.setAttribute("aria-label", "Reset the password for " + app.name);
    var ask = make("div", "", "well");
    ask.style.marginTop = "10px";
    shown(ask, false);
    ask.setAttribute("role", "group");
    ask.setAttribute("aria-label", "Reset the password for " + app.name + "?");
    var question = make("p", "Give the " + app.user + " account a new password? The old one stops working right away." +
      (app.id === "kolibri" ? " Kolibri also restarts, which interrupts anyone who is using it." : ""));
    question.setAttribute("role", "status");
    var yes = make("button", "Reset password", "btn btn-primary");
    var no = make("button", "Cancel", "btn btn-default");
    [question, yes, no].forEach(function (el) { ask.appendChild(el); });
    button.addEventListener("click", function () { shown(ask, true); shown(button, false); no.focus(); });
    no.addEventListener("click", function () { shown(ask, false); shown(button, true); button.focus(); });
    yes.addEventListener("click", function () {
      yes.disabled = no.disabled = true;
      question.textContent = "Setting a new password. This can take up to a minute.";
      send("reset", app.id).then(function (changed) {
        if (!li.parentNode) return; // the list closed meanwhile
        var fresh = row(changed);
        fresh.insertBefore(make("p", "This is the new password.", "text-success"), fresh.querySelector("button"));
        li.parentNode.replaceChild(fresh, li);
        var show = fresh.querySelector("button");
        show.click();
        show.focus();
      }).catch(function () {
        question.textContent = "The password couldn't be reset. Please close the list and open it again to see which password works now.";
        yes.disabled = no.disabled = false;
      });
    });
    li.appendChild(button);
    return ask;
  }

  function row(app) {
    var li = make("div");
    li.appendChild(make("hr"));
    li.appendChild(make("h3", app.name));
    var user = make("p", "Username: " + app.user);
    li.appendChild(user);
    if (app.password) {
      var secret = make("span", "••••••••");
      secret.style.cssText = "font-family:monospace; overflow-wrap:anywhere";
      var p = make("p", "Password: ");
      p.appendChild(secret);
      li.appendChild(p);
      var show = make("button", "Show", "btn btn-default");
      show.setAttribute("aria-label", "Show the password for " + app.name);
      show.addEventListener("click", function () {
        var hide = show.textContent === "Hide";
        secret.textContent = hide ? "••••••••" : app.password;
        show.textContent = hide ? "Show" : "Hide";
        show.setAttribute("aria-label", (hide ? "Show" : "Hide") + " the password for " + app.name);
      });
      var copier = make("button", "Copy", "btn btn-default");
      copier.setAttribute("aria-label", "Copy the password for " + app.name);
      copier.addEventListener("click", function () { copy(app.password, copier); });
      li.appendChild(show);
      li.appendChild(copier);
    }
    if (app.state === "changed") li.appendChild(make("p", "This password was changed in the app, so the box doesn't know it. Reset it to see it here.", "text-muted"));
    if (app.state === "published") li.appendChild(make("p", "This account has the password that IIAB publishes, so anyone can look it up. Reset it to get a new one.", "text-danger"));
    if (app.state === "unchecked") li.appendChild(make("p", "This is the password from setup. The app can't be reached now, so we couldn't check that it still works.", "text-muted"));
    if (!app.on) li.appendChild(make("p", "This app is turned off.", "text-muted"));
    var ask = resetter(app, li);
    if (app.on) {
      var open = make("a", "Open " + app.name);
      open.href = app.path;
      li.appendChild(open);
    }
    li.appendChild(ask);
    return li;
  }

  function close(text) {
    window.clearTimeout(closing);
    turn += 1;
    state = "closed";
    if (!$("passwordsList")) return; // the tab isn't there yet
    shown($("passwordsList"), false);
    $("passwordsApps").textContent = "";
    $("passwordsWarnings").textContent = "";
    shown($("passwordsOpen"), true);
    say(text || "");
  }

  function draw(list) {
    list.warnings.forEach(function (user) {
      $("passwordsWarnings").appendChild(make("div", "The password of " + user + ", which opens the Admin Console and the box itself, is one that anyone can look up. Change it under Utilities, in Change Password.", "alert alert-warning"));
    });
    list.apps.forEach(function (app) { $("passwordsApps").appendChild(row(app)); });
    if (!list.apps.length) $("passwordsApps").appendChild(make("p", "There are no passwords to list."));
    shown($("passwordsList"), true);
    state = "open";
    say("");
    closing = window.setTimeout(function () { close("The list closed after 5 minutes."); }, 300000);
  }

  // Opening the tab shows the list, without asking for the console's sign-in again.
  function open() {
    if (state !== "closed" || !$("passwordsList")) return;
    var mine = turn;
    state = "loading";
    shown($("passwordsOpen"), false);
    say("Checking each app. This can take a few seconds.");
    send("list").then(function (list) { if (mine === turn) draw(list); }).catch(function (err) {
      if (mine !== turn) return;
      close();
      say(err.message === "wrong" ? "The Admin Console's sign-in no longer works. Please reload the page and sign in again."
        : "The box didn't answer. Please try again in a minute.", true);
    });
  }
  window.fayaPasswords = open;

  function text(address) {
    return fetch(address, { cache: "no-store" }).then(function (r) {
      if (!r.ok) throw new Error("no answer");
      return r.text();
    });
  }

  // Ask the box for the list, or for one app's new password, signed in again each time.
  function send(what, app) {
    var keys = window.nacl.box.keyPair();
    var util = window.nacl.util;
    return Promise.all([text(auth + "get_pubkey"), text(auth + "get_nonce")]).then(function (got) {
      var sealed = window.nacl.box(util.decodeUTF8(window.authData.credentials), util.decodeBase64(got[1]), util.decodeBase64(got[0]), keys.secretKey);
      var headers = {
        "X-IIAB-Credentials": util.encodeBase64(sealed), "X-IIAB-Nonce": got[1],
        "X-IIAB-ClientKey": util.encodeBase64(keys.publicKey)
      };
      if (app) headers["X-Faya-App"] = app;
      return fetch("/admin/passwords/" + what, { method: "POST", cache: "no-store", headers: headers });
    }).then(function (r) {
      if (r.status === 403) throw new Error("wrong");
      if (!r.ok) throw new Error("no answer");
      return r.json();
    }).then(function (sent) {
      var opened = window.nacl.box.open(util.decodeBase64(sent.box), util.decodeBase64(sent.nonce), util.decodeBase64(sent.key), keys.secretKey);
      if (!opened) throw new Error("no answer");
      return JSON.parse(util.encodeUTF8(opened));
    });
  }

  // Signing out of the console closes the list, and so does leaving the page.
  var signOut = window.logOutUser;
  window.logOutUser = function () {
    close();
    return signOut.apply(this, arguments);
  };
  window.addEventListener("pagehide", function () { close(); });

  // The console turns its links on once it's ready. /admin/#Passwords then goes straight to this tab.
  var turnOn = window.navButtonsEvents;
  window.navButtonsEvents = function () {
    turnOn.apply(this, arguments);
    if (window.location.hash === "#Passwords") tab.children("a").trigger("click");
  };

  // The generator: the same words and rules as the box's own (files/admin-passwords.py).
  var words;
  function pick(count) {
    // Without favouring any word: numbers past the last full round are drawn again.
    var limit = Math.floor(4294967296 / count) * count;
    var draw = new Uint32Array(1);
    do { window.crypto.getRandomValues(draw); } while (draw[0] >= limit);
    return draw[0] % count;
  }
  function generate() {
    var ready = words ? Promise.resolve(words) : text("/admin/passwords/words.txt").then(function (list) {
      words = list.split("\n").filter(function (w) { return /^[a-z]+$/.test(w); });
      return words;
    });
    ready.then(function (list) {
      if (list.length < 7000) throw new Error("words");
      var password;
      do {
        password = [0, 0, 0, 0].map(function () { return list[pick(list.length)]; }).join("-");
      } while (password.length <= 15);
      $("passwordsMade").textContent = password;
      $("passwordsMake").textContent = "Make another";
      shown($("passwordsCopyMade"), true);
    }).catch(function () {
      words = null;
      $("passwordsMade").textContent = "The word list didn't load. Please try again.";
      shown($("passwordsCopyMade"), false);
    });
  }

  text("/admin/passwords/pane.html").then(function (html) {
    jq("#Passwords").html(html);
    jq("#Passwords ul.nav a").on("click", function (e) { e.preventDefault(); jq(this).tab("show"); });
    $("passwordsOpen").addEventListener("click", open);
    $("passwordsClose").addEventListener("click", function () { close(); });
    $("passwordsMake").addEventListener("click", generate);
    $("passwordsCopyMade").addEventListener("click", function () { copy($("passwordsMade").textContent, $("passwordsCopyMade")); });
    if (tab.hasClass("active")) open(); // opened before this arrived
  }).catch(function () {
    jq("#Passwords").text("This tab didn't load. Please reload the page.");
  });
})();
