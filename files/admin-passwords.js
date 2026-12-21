// faya-spot: the Passwords page (#17). It signs in the way IIAB's Admin Console does: the name and
// password go encrypted to the console's own check, and the list comes back encrypted for this page only.
(function () {
  "use strict";
  var $ = function (id) { return document.getElementById(id); };
  var auth = "/iiab-cmd-service/auth/";
  var closing;

  function say(text, bad) {
    $("message").textContent = text;
    $("message").className = bad ? "warn" : "";
  }

  function make(tag, text, className) {
    var el = document.createElement(tag);
    if (text) el.textContent = text;
    if (className) el.className = className;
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

  function row(app) {
    var li = make("li");
    li.appendChild(make("h3", app.name));
    var user = make("p", "Username: " + app.user);
    li.appendChild(user);
    if (app.password) {
      var secret = make("span", "••••••••", "secret");
      var p = make("p", "Password: ");
      p.appendChild(secret);
      li.appendChild(p);
      var show = make("button", "Show");
      show.type = "button";
      show.setAttribute("aria-label", "Show the password for " + app.name);
      show.addEventListener("click", function () {
        var shown = show.textContent === "Hide";
        secret.textContent = shown ? "••••••••" : app.password;
        show.textContent = shown ? "Show" : "Hide";
        show.setAttribute("aria-label", (shown ? "Show" : "Hide") + " the password for " + app.name);
      });
      var copier = make("button", "Copy");
      copier.type = "button";
      copier.setAttribute("aria-label", "Copy the password for " + app.name);
      copier.addEventListener("click", function () { copy(app.password, copier); });
      li.appendChild(show);
      li.appendChild(copier);
    }
    if (app.state === "changed") li.appendChild(make("p", "An admin changed this password, so it isn't stored here.", "about"));
    if (app.state === "published") li.appendChild(make("p", "This account has the password that IIAB publishes, so anyone can look it up. Please change it in the app.", "warn"));
    if (app.state === "unchecked") li.appendChild(make("p", "This is the password from setup. The app can't be reached now, so we couldn't check that it still works.", "about"));
    if (!app.on) li.appendChild(make("p", "This app is turned off.", "about"));
    else {
      var open = make("a", "Open " + app.name);
      open.href = app.path;
      li.appendChild(open);
    }
    return li;
  }

  function close(text) {
    window.clearTimeout(closing);
    $("list").hidden = true;
    $("apps").textContent = "";
    $("warnings").textContent = "";
    $("sign-in").hidden = false;
    say(text || "");
  }

  function draw(list) {
    list.warnings.forEach(function (user) {
      $("warnings").appendChild(make("li", "The password of " + user + ", which opens the Admin Console and the box itself, is one that anyone can look up. Change it in the Admin Console, under Utilities."));
    });
    list.apps.forEach(function (app) { $("apps").appendChild(row(app)); });
    if (!list.apps.length) $("apps").appendChild(make("li", "There are no passwords to list."));
    $("sign-in").hidden = true;
    $("list").hidden = false;
    say("");
    closing = window.setTimeout(function () { close("The list closed after 5 minutes."); }, 300000);
  }

  function text(address) {
    return fetch(address, { cache: "no-store" }).then(function (r) {
      if (!r.ok) throw new Error("no answer");
      return r.text();
    });
  }

  $("sign-in").addEventListener("submit", function (e) {
    e.preventDefault();
    var button = $("sign-in").querySelector("button");
    var keys = window.nacl.box.keyPair();
    var util = window.nacl.util;
    var credentials = $("user").value.trim() + ":" + $("password").value;
    button.disabled = true;
    say("Checking each app. This can take a few seconds.");
    Promise.all([text(auth + "get_pubkey"), text(auth + "get_nonce")]).then(function (got) {
      var sealed = window.nacl.box(util.decodeUTF8(credentials), util.decodeBase64(got[1]), util.decodeBase64(got[0]), keys.secretKey);
      return fetch("/admin/passwords/list", {
        method: "POST", cache: "no-store",
        headers: {
          "X-IIAB-Credentials": util.encodeBase64(sealed), "X-IIAB-Nonce": got[1],
          "X-IIAB-ClientKey": util.encodeBase64(keys.publicKey)
        }
      });
    }).then(function (r) {
      if (r.status === 403) throw new Error("wrong");
      if (!r.ok) throw new Error("no answer");
      return r.json();
    }).then(function (sent) {
      var opened = window.nacl.box.open(util.decodeBase64(sent.box), util.decodeBase64(sent.nonce), util.decodeBase64(sent.key), keys.secretKey);
      if (!opened) throw new Error("no answer");
      draw(JSON.parse(util.encodeUTF8(opened)));
    }).catch(function (err) {
      say(err.message === "wrong" ? "That username and password didn't work. Please try again."
        : "The box didn't answer. Please try again in a minute.", true);
    }).then(function () {
      $("password").value = "";
      button.disabled = false;
    });
  });
  $("close").addEventListener("click", function () { close(); });
  // Going back to this page after leaving it doesn't bring the list back.
  window.addEventListener("pagehide", function () { close(); });

  // The generator: the same words and rules as the box's own (files/admin-passwords.py).
  var words;
  function pick(count) {
    // Without favouring any word: numbers past the last full round are drawn again.
    var limit = Math.floor(4294967296 / count) * count;
    var draw = new Uint32Array(1);
    do { window.crypto.getRandomValues(draw); } while (draw[0] >= limit);
    return draw[0] % count;
  }
  $("make").addEventListener("click", function () {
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
      $("made").textContent = password;
      $("make").textContent = "Make another";
      $("copy-made").hidden = false;
    }).catch(function () {
      words = null;
      $("made").textContent = "The word list didn't load. Please try again.";
      $("copy-made").hidden = true;
    });
  });
  $("copy-made").addEventListener("click", function () { copy($("made").textContent, $("copy-made")); });
})();
