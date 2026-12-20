/* faya-spot: adds the Faya Spot home link to Kolibri's side menu. Hand-written, so the plugin
 * needs no JavaScript build step. It uses the shared module Kolibri's own plugins use for their
 * menu entries; if that isn't there (another Kolibri version), it quietly does nothing. */
(function () {
  "use strict";
  var BUNDLE = "faya_spot_home.side_nav";
  try {
    var template = document.querySelector('template[data-plugin="' + BUNDLE + '"]');
    var data = template ? JSON.parse(template.innerHTML.trim() || "{}") : {};
    var core = window.kolibriCoreAppGlobal;
    var nav = core && core["kolibri/composables/useNav"];
    if (!data.url || !nav || typeof nav.registerNavItem !== "function") return;
    nav.registerNavItem({ url: data.url, label: data.label || "Faya Home", icon: "home" });
  } catch (e) {
    if (window.console) console.warn("Faya Spot: couldn't add the home link to Kolibri's menu", e);
  }
})();
