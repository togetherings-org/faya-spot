// faya-spot (github.com/togetherings-org/faya-spot): the Home button (plans#29).
// nginx adds this script to every page the box serves (steps/85-home-button.sh). It draws a small
// tab at the top centre that goes back to the home page, named by FAYA_HOME_BUTTON_NAME. It stays off the home page itself
// and out of frames (Kolibri shows lessons and games in frames), and is styled from here, so it
// works within each app's own security rules.
(function () {
  "use strict";
  var LABEL = "Faya Home"; // the recipe writes FAYA_HOME_BUTTON_NAME here
  if (window.top !== window.self) return;
  var path = window.location.pathname;
  if (path === "/" || path === "/home" || path.indexOf("/home/") === 0) return;

  function draw() {
    if (!document.body || document.getElementById("faya-spot-home")) return;
    var link = document.createElement("a");
    link.id = "faya-spot-home";
    link.href = "/home/";
    link.setAttribute("aria-label", LABEL + " (home page)");
    link.innerHTML =
      '<svg aria-hidden="true" focusable="false" viewBox="0 0 24 24" width="14" height="14" fill="none" ' +
      'stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round">' +
      '<path d="M3 11l9-8 9 8"/><path d="M5 10v10h14V10"/></svg><span></span>';
    link.lastChild.textContent = LABEL;
    var s = link.style;
    s.setProperty("position", "fixed", "important");
    s.setProperty("top", "0", "important");
    s.setProperty("left", "50%", "important");
    s.setProperty("transform", "translateX(-50%)", "important");
    s.setProperty("z-index", "2147483000", "important");
    s.setProperty("display", "flex", "important");
    s.setProperty("align-items", "center", "important");
    s.setProperty("gap", "5px", "important");
    s.setProperty("margin", "0", "important");
    s.setProperty("padding", "3px 14px 5px", "important");
    s.setProperty("border-radius", "0 0 12px 12px", "important");
    s.setProperty("background", "#174ea6", "important");
    s.setProperty("color", "#ffffff", "important");
    s.setProperty("font", "600 14px/1.2 system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif", "important");
    s.setProperty("text-decoration", "none", "important");
    s.setProperty("box-shadow", "0 1px 4px rgba(0, 0, 0, 0.3)", "important");
    s.setProperty("opacity", "0.92", "important");
    link.addEventListener("mouseenter", function () { s.setProperty("opacity", "1", "important"); });
    link.addEventListener("mouseleave", function () { s.setProperty("opacity", "0.92", "important"); });
    link.addEventListener("focus", function () {
      s.setProperty("outline", "3px solid #f9ab00", "important");
      s.setProperty("opacity", "1", "important");
    });
    link.addEventListener("blur", function () { s.removeProperty("outline"); s.setProperty("opacity", "0.92", "important"); });
    document.body.appendChild(link);
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", draw);
  } else {
    draw();
  }
})();
