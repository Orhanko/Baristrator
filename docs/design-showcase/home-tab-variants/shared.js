/* Baristrator — home-tab variant gallery.
   Builds the phone skeleton, drives theme / location / type / search state,
   and delegates item-card rendering to window.VARIANT.renderItem(). */

(function () {
  "use strict";

  /* ---------------- icons ---------------- */
  const I = {
    cart: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="9" cy="20" r="1.6"/><circle cx="17" cy="20" r="1.6"/><path d="M3 4h2l2.4 11h10.2l2-8H6.2"/></svg>',
    glass: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M5 3h14l-7 9z"/><path d="M12 12v7"/><path d="M8 21h8"/></svg>',
    cup: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 8h12v6a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5z"/><path d="M16 9h2.5a2.5 2.5 0 0 1 0 5H16"/></svg>',
    bottle: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M10 3h4"/><path d="M10.5 3v4l-2.5 3v10a1.5 1.5 0 0 0 1.5 1.5h5A1.5 1.5 0 0 0 16 20V10l-2.5-3V3"/></svg>',
    beer: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 4h9v16a1 1 0 0 1-1 1H7a1 1 0 0 1-1-1z"/><path d="M15 8h2a2 2 0 0 1 2 2v4a2 2 0 0 1-2 2h-2"/><path d="M9 8v9M12 8v9"/></svg>',
    box: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 8l-9-5-9 5v8l9 5 9-5z"/><path d="M3 8l9 5 9-5"/><path d="M12 13v8"/></svg>',
    milk: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 2h6"/><path d="M9 2v3L6.5 9v11A2 2 0 0 0 8.5 22h7a2 2 0 0 0 2-2V9L15 5V2"/><path d="M6.5 13h11"/></svg>',
    search: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="11" cy="11" r="7"/><path d="M20 20l-3.2-3.2"/></svg>',
    sort: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M4 6h16M4 12h10M4 18h5"/></svg>',
    swap: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M7 8h13l-3.5-3.5"/><path d="M17 16H4l3.5 3.5"/></svg>',
    plus: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>',
    minus: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><path d="M5 12h14"/></svg>',
    truck: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M1 7h12v9H1z"/><path d="M13 10h4l3 3v3h-7"/><circle cx="5.5" cy="18.5" r="1.8"/><circle cx="16.5" cy="18.5" r="1.8"/></svg>',
    cartOut: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="9" cy="20" r="1.6"/><circle cx="17" cy="20" r="1.6"/><path d="M3 4h2l2.4 11h10.2l2-8H6.2"/><path d="M4 2l16 16"/></svg>',
    grip: '<svg viewBox="0 0 24 24" fill="currentColor"><circle cx="7" cy="7" r="1.5"/><circle cx="12" cy="7" r="1.5"/><circle cx="17" cy="7" r="1.5"/><circle cx="7" cy="12" r="1.5"/><circle cx="12" cy="12" r="1.5"/><circle cx="17" cy="12" r="1.5"/><circle cx="7" cy="17" r="1.5"/><circle cx="12" cy="17" r="1.5"/><circle cx="17" cy="17" r="1.5"/></svg>',
    more: '<svg viewBox="0 0 24 24" fill="currentColor"><circle cx="12" cy="5" r="1.8"/><circle cx="12" cy="12" r="1.8"/><circle cx="12" cy="19" r="1.8"/></svg>',
    home: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 10.5L12 3l9 7.5"/><path d="M5 9.5V21h14V9.5"/></svg>',
    total: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 4h16v16H4z"/><path d="M4 10h16M10 10v10"/></svg>',
    clock: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="12" cy="12" r="8.5"/><path d="M12 7v5l3.5 2"/></svg>',
    list: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M8 6h13M8 12h13M8 18h13"/><circle cx="4" cy="6" r="1"/><circle cx="4" cy="12" r="1"/><circle cx="4" cy="18" r="1"/></svg>',
    gear: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .34 1.87l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.7 1.7 0 0 0-1.87-.34 1.7 1.7 0 0 0-1 1.55V21a2 2 0 1 1-4 0v-.09a1.7 1.7 0 0 0-1-1.55 1.7 1.7 0 0 0-1.87.34l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.7 1.7 0 0 0 .34-1.87 1.7 1.7 0 0 0-1.55-1H3a2 2 0 1 1 0-4h.09a1.7 1.7 0 0 0 1.55-1 1.7 1.7 0 0 0-.34-1.87l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.7 1.7 0 0 0 1.87.34h.01a1.7 1.7 0 0 0 1-1.55V3a2 2 0 1 1 4 0v.09a1.7 1.7 0 0 0 1 1.55 1.7 1.7 0 0 0 1.87-.34l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.7 1.7 0 0 0-.34 1.87v.01a1.7 1.7 0 0 0 1.55 1H21a2 2 0 1 1 0 4h-.09a1.7 1.7 0 0 0-1.55 1z"/></svg>',
    wifi: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M5 12a10.5 10.5 0 0 1 14 0"/><path d="M8.5 15.5a5.5 5.5 0 0 1 7 0"/><circle cx="12" cy="19" r="1.3" fill="currentColor" stroke="none"/></svg>',
    battery: '<svg viewBox="0 0 28 24" fill="none" stroke="currentColor" stroke-width="1.6"><rect x="2" y="8" width="19" height="9" rx="2.6"/><rect x="4" y="10" width="13" height="5" rx="1.2" fill="currentColor" stroke="none"/><path d="M23 11v3.5" stroke-linecap="round"/></svg>',
    beans: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><ellipse cx="8.5" cy="9" rx="4.5" ry="6" transform="rotate(-25 8.5 9)"/><path d="M6.5 5.4c1.8 1.5 2.4 4.6 1.2 7.2" /><ellipse cx="15.5" cy="15" rx="4.5" ry="6" transform="rotate(-25 15.5 15)"/><path d="M13.5 11.4c1.8 1.5 2.4 4.6 1.2 7.2"/></svg>',
    searchOff: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><circle cx="11" cy="11" r="7"/><path d="M20 20l-3.2-3.2"/><path d="M8 11h6"/></svg>',
  };
  window.ICONS = I;

  /* ---------------- data (mirrors the real app's inventory) ---------------- */
  const ITEMS = [
    { id: 1,  name: "coca cola zero",  icon: "cart",   type: "prodaja",   unit: "kom", price: "3.50 KM",              sank: 115,  skl: 31 },
    { id: 2,  name: "Jeger",           icon: "glass",  type: "prodaja",   unit: "L",   price: "0.05 L — 4.50 KM",     sank: 0.65, skl: 2 },
    { id: 3,  name: "Cocta",           icon: "bottle", type: "prodaja",   unit: "kom", price: "3.00 KM",              sank: 10,   skl: 6,  low: 12 },
    { id: 4,  name: "Coca Cola",       icon: "cart",   type: "prodaja",   unit: "kom", price: "3.50 KM",              sank: 48,   skl: 24 },
    { id: 5,  name: "Fanta",           icon: "bottle", type: "prodaja",   unit: "kom", price: "3.00 KM",              sank: 32,   skl: 12 },
    { id: 6,  name: "Sarajevsko pivo", icon: "beer",   type: "prodaja",   unit: "kom", price: "4.00 KM",              sank: 26,   skl: 48 },
    { id: 7,  name: "Jana voda",       icon: "bottle", type: "prodaja",   unit: "kom", price: "2.50 KM",              sank: 40,   skl: 20 },
    { id: 8,  name: "Vlašić kiseljak", icon: "bottle", type: "prodaja",   unit: "kom", price: "2.50 KM",              sank: 3,    skl: 0,  low: 6 },
    { id: 9,  name: "Kafa",            icon: "beans",  type: "materijal", unit: "kg",  price: null,                   sank: 3.2,  skl: 5 },
    { id: 10, name: "Mlijeko",         icon: "milk",   type: "materijal", unit: "L",   price: null,                   sank: 4,    skl: 12 },
    { id: 11, name: "Šećer",           icon: "box",    type: "materijal", unit: "kg",  price: null,                   sank: 1.5,  skl: 10, low: 2 },
    { id: 12, name: "Plastične čaše",  icon: "cup",    type: "materijal", unit: "kom", price: null,                   sank: 80,   skl: 200 },
    { id: 13, name: "Salvete",         icon: "box",    type: "materijal", unit: "kom", price: null,                   sank: 120,  skl: 400 },
  ];

  const state = {
    theme: "dark",
    location: "sank",     // 'sank' | 'skladiste'
    type: "prodaja",      // 'prodaja' | 'materijal'
    query: "",
    searchOpen: false,
    entered: false,
  };
  window.MOCK_STATE = state;

  const fmtQty = (n) => (Number.isInteger(n) ? String(n) : String(n).replace(".", ","));
  window.fmtQty = fmtQty;
  window.qtyOf = (item) => (state.location === "sank" ? item.sank : item.skl);
  window.isLow = (item) => item.low != null && window.qtyOf(item) <= item.low;

  /* ---------------- skeleton ---------------- */
  const V = window.VARIANT || {};
  const HMAX = V.headerMax || 268;
  const HMIN = V.headerMin || (104 + (V.seamHeight || 26) + 52);

  function chromeHTML() {
    const pager = V.pager || {};
    return `
    <div class="chrome">
      <div class="chrome-top">
        <a class="back" href="index.html">← Sve varijante</a>
        <div class="chrome-controls">
          <button class="btn-ghost" id="themeBtn">◐ Tamna / svijetla tema</button>
        </div>
      </div>
      <div class="chrome-title">
        <div class="kicker">Varijanta ${V.number} · Početna — lista artikala</div>
        <h1>${V.title}</h1>
        <p class="thesis">${V.thesis}</p>
      </div>
      <div class="stage">
        <div class="phone"><div class="screen" id="screen" data-theme="dark">
          <div class="island"></div>
          <div class="statusbar"><span>13:24</span><span class="status-icons">${I.wifi}${I.battery}</span></div>

          <div class="scroll" id="scroll">
            <div class="body-pad" id="bodyPad"></div>
            <div class="filter-row">
              <div class="type-seg seg" id="typeSeg">
                <button data-type="prodaja">${I.cart}<span>Za prodaju</span></button>
                <button data-type="materijal">${I.box}<span>Materijal</span></button>
              </div>
              <button class="search-btn" id="searchBtn" aria-label="Pretraga">${I.search}</button>
            </div>
            <div class="search-wrap" id="searchWrap">
              <input id="searchInput" type="text" placeholder="Pretraži artikle…" />
            </div>
            <div class="list-area" id="listArea"></div>
          </div>

          <div class="app-header" id="appHeader">
            <div class="header-bg"></div>
            <div class="header-nav">
              <div class="avatar-btn">A</div>
              <button class="icon-btn-glass" aria-label="Sortiranje">${I.sort}</button>
            </div>
            <div class="header-title" id="headerTitle">
              <div class="venue">Bordeaux</div>
              <div class="refreshed">Osvježeno: 13:24</div>
            </div>
            <div class="header-title-compact" id="headerTitleCompact">Bordeaux</div>
            <div class="loc-row">
              <div class="seg" id="locSeg">
                <button data-loc="sank">${I.beer}<span>Šank</span></button>
                <button data-loc="skladiste">${I.box}<span>Skladište</span></button>
              </div>
            </div>
            <div class="seam">${V.seamSVG || ""}</div>
          </div>

          <div class="bottom-nav">
            <div class="tab active">${I.home}<span>Početna</span></div>
            <div class="tab">${I.total}<span>Total</span></div>
            <div class="tab">${I.clock}<span>Smjene</span><span class="dot"></span></div>
            <div class="tab">${I.list}<span>Zapisnici</span></div>
            <div class="tab">${I.gear}<span>Postavke</span></div>
          </div>
          <div class="home-indicator"></div>
        </div></div>

        <aside class="variant-notes">
          <h2>Šta je drugačije</h2>
          <ul>${(V.notes || []).map((n) => `<li>${n}</li>`).join("")}</ul>
          <div class="pager">
            ${pager.prev ? `<a href="${pager.prev}">← Prethodna</a>` : ""}
            ${pager.next ? `<a href="${pager.next}">Sljedeća →</a>` : ""}
          </div>
        </aside>
      </div>
    </div>`;
  }

  document.getElementById("root").innerHTML = chromeHTML();
  const params = new URLSearchParams(location.search);
  if (params.has("embed")) document.body.classList.add("embed");
  if (params.get("theme") === "light") state.theme = "light";

  const $ = (id) => document.getElementById(id);
  const screen = $("screen");
  screen.dataset.theme = state.theme;
  const scroll = $("scroll");
  const header = $("appHeader");
  const bodyPad = $("bodyPad");
  const listArea = $("listArea");

  /* ---------------- rendering ---------------- */
  function renderToggles() {
    $("locSeg").querySelectorAll("button").forEach((b) => {
      const on = b.dataset.loc === state.location;
      b.className = on ? (state.location === "sank" ? "active-amber" : "active-blue") : "";
    });
    $("typeSeg").querySelectorAll("button").forEach((b) => {
      const on = b.dataset.type === state.type;
      b.className = on ? (state.type === "prodaja" ? "active-green" : "active-slate") : "";
    });
  }

  function visibleItems() {
    const q = state.query.trim().toLowerCase();
    return ITEMS.filter(
      (it) => it.type === state.type && (!q || it.name.toLowerCase().includes(q))
    );
  }

  function renderList() {
    const items = visibleItems();
    if (!items.length) {
      listArea.innerHTML = `
        <div class="empty-state">
          ${I.searchOff}
          <div class="t">Nema artikala</div>
          <div class="s">Nijedan artikal ne odgovara pretrazi.<br/>Pokušajte drugi pojam ili obrišite filter.</div>
        </div>`;
      return;
    }
    listArea.innerHTML = V.renderList
      ? V.renderList(items, state)
      : items.map((it, i) => V.renderItem(it, state, i)).join("");
    if (!state.entered) {
      state.entered = true;
      listArea.classList.add("enter");
      listArea.querySelectorAll(".item-anim").forEach((el, i) => {
        el.style.animationDelay = `${80 + i * 45}ms`;
      });
      setTimeout(() => listArea.classList.remove("enter"), 1400);
    }
  }

  function renderAll() {
    renderToggles();
    renderList();
    if (V.afterRender) V.afterRender(state);
  }

  /* ---------------- collapse ---------------- */
  function applyCollapse() {
    const s = Math.max(0, scroll.scrollTop);
    const range = HMAX - HMIN;
    const k = Math.min(1, s / range);
    const h = Math.max(HMIN, HMAX - s);
    header.style.height = h + "px";
    const title = $("headerTitle");
    const compact = $("headerTitleCompact");
    // expanded title sits above the toggle row; fades/shrinks away as we collapse
    title.style.top = 108 - 40 * k + "px";
    title.style.opacity = String(Math.max(0, 1 - k * 1.6));
    title.style.transform = `scale(${1 - 0.2 * k})`;
    compact.style.opacity = String(Math.max(0, (k - 0.65) / 0.35));
    if (V.onCollapse) V.onCollapse(k, header);
  }

  bodyPad.style.paddingTop = HMAX + "px";
  scroll.addEventListener("scroll", applyCollapse, { passive: true });
  applyCollapse();

  /* ---------------- interactions ---------------- */
  $("themeBtn").addEventListener("click", () => {
    state.theme = state.theme === "dark" ? "light" : "dark";
    screen.dataset.theme = state.theme;
  });
  $("locSeg").addEventListener("click", (e) => {
    const b = e.target.closest("button");
    if (!b) return;
    state.location = b.dataset.loc;
    renderAll();
  });
  $("typeSeg").addEventListener("click", (e) => {
    const b = e.target.closest("button");
    if (!b) return;
    state.type = b.dataset.type;
    renderAll();
  });
  $("searchBtn").addEventListener("click", () => {
    state.searchOpen = !state.searchOpen;
    $("searchWrap").classList.toggle("open", state.searchOpen);
    $("searchBtn").classList.toggle("open", state.searchOpen);
    if (state.searchOpen) $("searchInput").focus();
    else { state.query = ""; $("searchInput").value = ""; renderList(); }
  });
  $("searchInput").addEventListener("input", (e) => {
    state.query = e.target.value;
    renderList();
  });

  renderAll();
})();
