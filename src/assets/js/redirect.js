(function () {
  var current = document.currentScript;
  if (!current) return;
  var to = current.getAttribute("data-to");
  if (!to) return;
  var mode = current.getAttribute("data-hash") || "";
  var hash = window.location.hash || "";
  if (mode === "append") {
    location.replace(to + hash);
    return;
  }
  if (mode === "theming") {
    var keep = { "#theming": 1 };
    location.replace(keep[hash] ? to + hash : to + "#theming");
    return;
  }
  location.replace(to);
})();
