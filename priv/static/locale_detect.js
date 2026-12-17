// First visit: navigator.languages. A de* tag is German, anything else is
// English. A manual choice lives in the bd_locale cookie and is left alone.
// bd_nav only records the measurement so the next request can use it when
// Accept-Language was missing. One reload, then stop.
(function () {
  function read(name) {
    var match = document.cookie.match(new RegExp("(?:^|; )" + name + "=([^;]*)"));
    return match ? decodeURIComponent(match[1]) : "";
  }

  var manual = read("bd_locale");
  if (manual === "de" || manual === "en") return;

  var tags = (navigator.languages && navigator.languages.length)
    ? navigator.languages
    : [navigator.language || "en"];
  var detected = "en";
  for (var i = 0; i < tags.length; i++) {
    var primary = String(tags[i] || "").toLowerCase().split(/[-_]/)[0];
    detected = primary === "de" ? "de" : "en";
    break;
  }

  var current = String(document.documentElement.lang || "en").toLowerCase().split("-")[0];
  if (read("bd_nav") !== detected) {
    document.cookie = "bd_nav=" + detected + "; Path=/; Max-Age=86400; SameSite=Lax";
  }
  if (current !== detected && sessionStorage.getItem("bd_nav_try") !== detected) {
    sessionStorage.setItem("bd_nav_try", detected);
    location.reload();
  }
})();
