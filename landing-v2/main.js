/* main.js — no dependencies. Two responsibilities: the nav disclosure, and
 * reveal-on-scroll. The page renders completely with this file absent. */

(function () {
  "use strict";

  /* ---- Nav disclosure ---------------------------------------------------- */

  var toggle = document.querySelector(".nav-toggle");
  var nav = document.getElementById("site-nav");

  if (toggle && nav) {
    var isOpen = function () {
      return toggle.getAttribute("aria-expanded") === "true";
    };

    var setOpen = function (open) {
      nav.classList.toggle("is-open", open);
      toggle.setAttribute("aria-expanded", String(open));
      toggle.setAttribute("aria-label", open ? "Zatvori navigaciju" : "Otvori navigaciju");
    };

    toggle.addEventListener("click", function () {
      setOpen(!isOpen());
    });

    // Following a link closes the menu.
    nav.addEventListener("click", function (event) {
      if (event.target.closest("a")) setOpen(false);
    });

    // Escape closes and returns focus to the toggle.
    document.addEventListener("keydown", function (event) {
      if (event.key === "Escape" && isOpen()) {
        setOpen(false);
        toggle.focus();
      }
    });

    // Clicking outside closes.
    document.addEventListener("click", function (event) {
      if (!isOpen()) return;
      if (nav.contains(event.target) || toggle.contains(event.target)) return;
      setOpen(false);
    });
  }

  /* ---- Reveal on scroll -------------------------------------------------- */

  if (
    window.matchMedia("(prefers-reduced-motion: reduce)").matches ||
    !("IntersectionObserver" in window)
  ) {
    return;
  }

  var observer = new IntersectionObserver(
    function (entries) {
      entries.forEach(function (entry) {
        if (!entry.isIntersecting) return;
        entry.target.classList.add("is-visible");
        observer.unobserve(entry.target);
      });
    },
    { rootMargin: "0px 0px -10% 0px" }
  );

  Array.prototype.forEach.call(document.querySelectorAll("[data-reveal]"), function (el) {
    // Anything already on screen at load is left alone — animating it in would
    // read as a flash rather than an entrance.
    if (el.getBoundingClientRect().top < window.innerHeight) return;

    // js-reveal is added HERE, never in the HTML, so a failed or disabled
    // script leaves content visible instead of stuck at opacity 0.
    el.classList.add("js-reveal");
    observer.observe(el);
  });
})();
