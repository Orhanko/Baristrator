# landing-v2 — Design

**Date:** 2026-07-31
**Status:** Approved for planning
**Scope:** A new marketing landing page at `landing-v2/`. The existing `landing/` is left untouched.

---

## 1. Goal

Give Baristrator a landing page that makes a café or bar owner want to get in touch. The page
states what the app is, what problem it solves, and why a venue should choose it.

It is **a pitch, not a manual**. It does not tour the app's screens, tabs, or end-to-end
workflow. Mechanism appears only where it makes the promise credible.

**Central promise:** an end of shift without paper and without calculating by hand.

---

## 2. Hard constraints

These are non-negotiable and every implementation decision defers to them.

1. **Content sources are `PRODUCT.md` and `PRODUCT-impeccable.md` only.** No other source may
   introduce a user-visible claim.
2. **Nothing may be invented** — no features, testimonials, user counts, pricing, awards,
   company details, addresses, social links, or logos.
3. **No quantified claims.** `PRODUCT.md` says shift-closing is *accelerated*; it never states
   a duration. Copy says *brže* / *bez ručnog računanja*, never "za nekoliko minuta", "za 5
   minuta", "2 sata manje", or any figure. If a real measured figure is supplied later, it may
   be added — until then, none.
4. **Screenshots are permitted, with conditions (§8).** Originally deferred; enabled once
   `screenshots/` was supplied. Any screenshot must be cropped free of simulator chrome, must
   not show the `Bordeaux` venue name — flagged in `PRODUCT-impeccable.md` as development data,
   so publishing it would read as a customer reference — and must not display test data that
   makes the product look broken (multi-day shift durations, cash shortfalls).
5. **Bosnian only.** No English version, no language toggle. Bosnian-only and KM are a
   deliberate, durable product constraint (`PRODUCT-impeccable.md`, Operating Context).
6. **`landing/` is not modified.** v1 stays intact as a comparison and fallback.

---

## 3. Decisions

| Decision | Choice | Rationale |
|---|---|---|
| Language | Bosnian only | Matches v1 and the product's durable single-region constraint |
| Visual direction | Dark-first "back bar" | Espresso warmth on near-black; matches the app's dark Smjene screen |
| Tone | Calm and technical | Precise and unhurried; persuades by recognition rather than hype |
| Narrative | "Kraj smjene" — anchored in the nightly close | Gives every section a reason to exist; needs no invented numbers |
| Mechanism depth | One proof section, lightly | Enough to be credible without becoming documentation |
| Sections | Seven | Room to build interest, short enough to read in one pass |
| Visuals | Editorial type + one restrained diagram | Feels designed, not documented |
| Stack | `landing-v2/`, static HTML + CSS + JS, no build | Mirrors v1's zero-tooling setup; the repo has no web toolchain |

---

## 4. Architecture

```
landing-v2/
  index.html          seven <section> elements, semantic landmarks
  styles/
    tokens.css        custom properties only — colour, type, spacing, radii
    base.css          reset, element defaults, shared primitives
    sections.css      per-section layout
  main.js             nav disclosure + reveal-on-scroll, no dependencies
```

Three stylesheets rather than v1's single 719-line `styles.css`. The boundary is functional:
`tokens.css` is re-tunable without touching layout; `sections.css` is restructurable without
touching the button, eyebrow, and container primitives in `base.css`.

Loaded as three `<link>` tags in that order — not `@import`, which would serialise the fetches.

No build step, no package manager, no dependencies. The page opens correctly from the
filesystem.

---

## 5. Design tokens

`.impeccable/design.json` is a **light-mode app palette**. landing-v2 derives from it rather
than copying it: the espresso and tan hues carry over verbatim; only surface and ink values are
new. The page stays recognisably the same system as the app while going dark-first.

### Colour

| Token | Value | Origin |
|---|---|---|
| `--bg` | `#161311` | New. Warm near-black, espresso-tinted rather than neutral grey |
| `--surface` | `#201b18` | New. Cards, raised panels |
| `--surface-raised` | `#2a2320` | New. Hover and nested surfaces |
| `--text` | `#f2ede9` | New. Warm paper-white |
| `--text-muted` | `#b3a79f` | New. Secondary prose |
| `--espresso` | `#8e6a55` | `design.json` `espresso`, verbatim |
| `--tan` | `#e7b48a` | `design.json` `espresso-tan`, verbatim |
| `--bar` | `#f9a825` | `design.json` `bar-amber`. Proof-section diagram only |
| `--storage` | `#1e88e5` | `design.json` `storage-blue`. Proof-section diagram only |
| `--line` | `rgba(231, 180, 138, 0.14)` | Derived from `--tan`. Hairlines |

**Contrast rule (binding).** `--espresso` on `--bg` is estimated near 3.5:1 and is therefore
**barred from any body-text rule**. It is used only for borders, fills, and large display type.
`--tan` is the accent that text uses. The primary button is a `--tan` fill with a `--bg` label
— not the reverse.

**Measured** (WCAG 2.1 relative luminance, computed at implementation):

| Pair | Ratio | Required | |
|---|---|---|---|
| `--text` on `--bg` | 15.91 | 4.5 | pass |
| `--text` on `--surface` | 14.67 | 4.5 | pass |
| `--text-muted` on `--bg` | 7.88 | 4.5 | pass |
| `--text-muted` on `--surface` | 7.26 | 4.5 | pass |
| `--tan` on `--bg` (eyebrow) | 9.95 | 4.5 | pass |
| `--tan` on `--surface` (card h3) | 9.17 | 4.5 | pass |
| `--bg` on `--tan` (primary button) | 9.95 | 4.5 | pass |
| `--bg` on button hover `#f0c8a6` | 11.91 | 4.5 | pass |
| `--tan` focus ring on `--bg` | 9.95 | 3.0 | pass |
| `--espresso` border/fill on `--bg` | 3.83 | 3.0 | pass |
| `--bar` diagram stroke on `--bg` | 9.39 | 3.0 | pass |
| `--storage` diagram stroke on `--bg` | 5.03 | 3.0 | pass |

`--espresso` measures 3.83 — above the 3:1 needed for non-text UI, below the 4.5:1 needed for
body text. The rule barring it from text rules therefore stands as written.

`--bar` and `--storage` appear **only** inside the section 6 diagram. They must not leak into
general page styling.

### Typography

The `system-ui` stack from `design.json` is kept verbatim — no webfont, so no network
dependency and no FOUT. `design.json`'s scale tops out at 22px, far too small for a landing
hero, so landing-v2 adds a fluid scale on top:

| Token | Value |
|---|---|
| `--fs-display` | `clamp(2.5rem, 6vw, 4.5rem)` |
| `--fs-h2` | `clamp(1.75rem, 3.5vw, 2.75rem)` |
| `--fs-h3` | `1.125rem` |
| `--fs-body` | `clamp(1rem, 1.2vw, 1.125rem)` |
| `--fs-eyebrow` | `0.8125rem`, weight 600, letter-spacing `0.08em`, uppercase |

Line height: 1.1 for display, 1.2 for headings, 1.6 for body. Body measure caps at `68ch`.

### Spacing and radii

`design.json`'s 4 / 8 / 12 / 16 / 24 scale is extended with section rhythm:
`--space-2xl: 48px`, `--space-3xl: 80px`, `--space-4xl: 128px`.

Radii reuse `--radius-lg: 12px` and add `--radius-xl: 20px` for large panels.

---

## 6. Sections

Seven sections. Copy below is a **direction** — exact wording may be refined during
implementation, but the *claims* are fixed and every one traces to §7.

Document head: `lang="bs"`, title `Baristrator | Zalihe i smjene za kafiće i barove`,
meta description naming stock in šank and skladište, shifts, and end-of-shift reconciliation
without paper.

**Nav:** Rješenje · Šta dobijate · Zašto tačno · Kontakt. The problem and audience sections are
deliberately not linked — the nav is a shortcut list, not a table of contents.

**Heading levels.** The hero h1 is the page's only `h1`. Every section heading is an `h2`. The
four outcome-card headings (§4) and the two audience-block headings (§5) are `h3`. Nothing
below `h3` is used. Eyebrows are `<p>`, never headings — they carry no document structure.

### 1. Hero

**Product-led split.** Copy left, the real app device right, left-aligned rather than centred.

- eyebrow — `Za kafiće i barove`
- h1 — `Kraj smjene bez papira i ručnog računanja.`
- sub — `Baristrator vodi zalihe i smjene vašeg lokala na telefonu — od početnog novca do obračuna na kraju smjene.`
- primary button `Kontaktirajte nas` → `#kontakt`; secondary `Kako radi` → `#rjesenje`
- visual — `assets/shot-ukupno-stanje.png`

**The device is the hero's one decisive move.** `.hero-visual` is a window deliberately shorter
than the image, and `.hero` clips the overflow, so the device's lower edge is cut by the
section boundary and the app reads as continuing past the fold. Below 900px the composition
stacks: copy, then device, still clipped.

The original hero was centred type on flat background with no image — the only section that
opted out of every device the rest of the page uses. Putting real product evidence above the
fold is what makes the page legible at a glance; it is not decoration.

### 2. Problem — `#problem`

Editorial prose, no cards. The h2 is set at near-display scale and carries the section.

- eyebrow — `Poznata situacija`
- h2 — `Svaki artikal se zapisuje rukom. Na kraju smjene sve se slaže ponovo.`
- body, 2–3 sentences: paperwork accumulates; the manager spends time calculating the shift by
  hand; reviewing a finished shift takes a while, so decisions about running the venue wait.

Every claim here comes from `PRODUCT.md:3` and nowhere else.

### 3. Rješenje — `#rjesenje`

Exactly three sentences. Not four.

- eyebrow — `Rješenje`
- h2 — `Zalihe i smjene na jednom mjestu.`
- ① `Baristrator je mobilna aplikacija za kafiće i barove koja prati zalihe i vodi smjene.`
- ② `Smjena se otvara s početnim novcem, prodaja i troškovi se bilježe tokom rada, a na kraju aplikacija uporedi očekivani iznos sa prebrojanim novcem.`
- ③ `Menadžer u svakom trenutku vidi količinu svakog artikla i na osnovu toga planira nabavku.`

**The screenshot slot lives in this section** and is enabled (§8).

### 4. Šta dobijate — `#dobijate`

Four outcome cards on `--surface` with `--line` hairline borders. Grid: 1 column below 720px,
2 columns from 720px, 4 columns from 1100px.

| Card heading | Body |
|---|---|
| `Brži kraj smjene` | Obračun se ne radi ručno. Aplikacija uporedi početni novac, prodaju i troškove sa novcem prebrojanim u kasi i pokaže razliku. |
| `Stanje bez papira` | Količina svakog artikla je na telefonu, odvojeno za šank i skladište. |
| `Lakša nabavka` | Kad vidite stvarno stanje, lakše planirate šta naručiti. Za svaki artikal možete postaviti niski i kritični prag. |
| `Greške ne kvare obračun` | Pogrešno unesena roba ili prodaja ispravlja se kao ispravka, a ne kao prodaja — pa iznos smjene ostaje tačan. |

The fourth card deliberately sets up section 6.

### 5. Za koga je — `#za-koga`

Two short blocks side by side, plus one closing line spanning both.

- eyebrow — `Za koga je`
- h2 — `Za vlasnike, menadžere i njihov tim.`
- **Vlasnik i menadžer** — `Postavljaju artikle i cijene, prate smjene, ispravljaju greške i pregledaju završene smjene.`
- **Zaposlenici** — `Rade u aktivnoj smjeni — bilježe prodaju i stanje šanka, u okviru onoga što im menadžer dozvoli.`
- closing — `Svaki lokal je odvojen. Korisnik vidi samo podatke svog lokala.`

### 6. Zašto tačno — `#zasto-tacno`

The single proof section, and the page's only diagram.

- eyebrow — `Zašto brojkama možete vjerovati`
- h2 — `Šank i skladište su dvije odvojene količine.`
- body, ~2 sentences — `Roba u šanku i roba u skladištu vode se odvojeno, a svaki prenos između njih se bilježi. Svaka promjena se upisuje kao ono što zaista jeste, pa ispravka greške nikada ne uđe u prodaju — i iznos smjene ostaje tačan.`

**Deliberate restraint.** This section does **not** enumerate Nabavka / Prodaja / Premještaj /
Ispravka. Naming all four is the point at which a proof section becomes documentation. If the
section reads thin in review, adding a compact four-term row is the agreed escape hatch — but
it ships without it.

**The diagram.** Inline SVG, static, no animation. Two labelled nodes — `SKLADIŠTE` with a
`--storage` hairline and `ŠANK` with a `--bar` hairline — a transfer arrow between them, and a
sale arrow leaving Šank. Thin strokes, no fills. `role="img"` with `<title>` and `<desc>`. Node
labels are real text, so colour never solely carries meaning.

### 7. Kontakt — `#kontakt`

- h2 — `Želite vidjeti Baristrator u svom lokalu?`
- body, one sentence — `Pišite nam — rado ćemo odgovoriti na pitanja o aplikaciji.`
- button `Pišite nam` → `mailto:` built from a single `CONTACT_EMAIL` constant, defined in one
  place and marked with a comment.
- footer — product name and year. Nothing else.

**No demo promise, no trial, no price, no availability claim, no timeline.** The section
invites contact and says nothing about what follows from it.

**`CONTACT_EMAIL` is unresolved** (§11). `hello@baristrator.app` appears in
`landing/index.html:157` but is unverified and may itself be a placeholder; it must not be
carried forward on the assumption that it works.

---

## 7. Claim provenance

Every user-visible claim maps to a source line. **Implementation must not ship a sentence
without a row here.** This is the primary defence against invention.

| § | Claim | Source |
|---|---|---|
| 1 | For cafés and bars | `PRODUCT.md:3`; `PRODUCT-impeccable.md` Product Purpose |
| 1 | Ends the paper and the manual calculation | `PRODUCT.md:3` |
| 1 | Tracks stock and runs shifts on a phone | `PRODUCT.md:3`, `:111` |
| 1 | From starting cash to end-of-shift reconciliation | `PRODUCT.md:65`, `:70`, `:111` |
| 2 | Every article is written down by hand | `PRODUCT.md:3` |
| 2 | Paperwork accumulates | `PRODUCT.md:3` |
| 2 | Manager spends time calculating the shift | `PRODUCT.md:3` |
| 2 | Reviewing a finished shift is slow, so decisions wait | `PRODUCT.md:3` |
| 3 | Mobile app for cafés and bars, stock + shifts | `PRODUCT.md:3`, `:123` |
| 3 | Shift opens with starting cash | `PRODUCT.md:65`, `:111` |
| 3 | Sales and costs recorded during service | `PRODUCT.md:68`, `:69`, `:111` |
| 3 | App compares expected against counted cash | `PRODUCT.md:70`, `:111` |
| 3 | Manager sees every article's quantity, plans ordering | `PRODUCT.md:3`, `:48` |
| 1 | Hero screenshot alt: total stock per item, split Šank/Skladište | `PRODUCT.md:60` |
| 3 | Rješenje screenshot alt: log entries for adding and removing stock | `PRODUCT.md:76`, `:78` |
| 4 | Less manual work, more accurate numbers (section h2) | `PRODUCT.md:3`, `:56`, `:113` |
| 4a | Reconciliation is not done by hand | `PRODUCT.md:70`, `:111` |
| 4a | Starting cash + sales − costs vs counted cash, shows the difference | `PRODUCT.md:70`, `:74`, `:111` |
| 4b | Per-article quantity on the phone | `PRODUCT.md:3`, `:48` |
| 4b | Šank and skladište kept separately | `PRODUCT.md:48`, `:60`; `PRODUCT-impeccable.md` Positioning |
| 4c | Real stock makes ordering easier | `PRODUCT.md:3` |
| 4c | Per-item low and critical thresholds | `PRODUCT.md:90` |
| 4d | Mis-entered stock or sale is corrected as a correction, not a sale | `PRODUCT.md:56`, `:113` |
| 4d | Shift total stays correct | `PRODUCT.md:113`; `PRODUCT-impeccable.md` Principle 1 |
| 5 | Manager sets up items and prices | `PRODUCT.md:86` |
| 5 | Manager follows shifts and reviews completed ones | `PRODUCT.md:74` |
| 5 | Manager corrects mistakes | `PRODUCT.md:56`, `:113` |
| 5 | Employees work the active shift, record sales and bar stock | `PRODUCT.md:95`, `:97` |
| 5 | Employees act within what the manager permits | `PRODUCT.md:67`, `:97` |
| 5 | Each venue is isolated; a user sees only their own | `PRODUCT.md:138`; `PRODUCT-impeccable.md` Principle 5 |
| 6 | Šank and skladište are two separate quantities | `PRODUCT.md:48`, `:60` |
| 6 | Transfers between them are recorded | `PRODUCT.md:55`, `:78` |
| 6 | Each change is recorded as the kind of event it was | `PRODUCT-impeccable.md` Positioning |
| 6 | A correction never counts as a sale | `PRODUCT.md:56` |
| 6 | Diagram: each location holds its own quantity (`vlastita količina`) | `PRODUCT.md:48`, `:60` |

---

## 8. Screenshot contract

Two screenshots ship, both cropped to 700 × 1446 from 936 × 1770 exports.

| Where | Asset | Source |
|---|---|---|
| Hero | `assets/shot-ukupno-stanje.png` | `screenshots/…13.24.46.png` |
| Rješenje (§6.3) | `assets/shot-zapisnici.png` | `screenshots/…13.24.59.png` |

- **Aspect ratio `--shot-aspect: 700 / 1446`**, matching both cropped assets.
- **Why these two.** They are the only supplied exports simultaneously free of the `Bordeaux`
  venue name and free of implausible test data. Ukupno stanje shows each item's quantity split
  across Šank and Skladište, which is the page's central claim, so it leads. Zapisnici shows
  who did what, supporting the Rješenje copy.
- The hero image is `fetchpriority="high"` (above the fold); the Rješenje image is
  `loading="lazy"`.
- **Cropping is mandatory.** Every export in `screenshots/` carries an iOS Simulator toolbar
  ("iPhone 17 Pro / iOS 26.4" with window controls) across the top. It is cropped away. The
  crop bounds were measured from pixel data, not estimated.
- **No CSS device bezel and no plate.** The exports are already rendered inside a device frame
  on a **transparent** background, so the device blends into the page. A drawn bezel would
  double-frame it. The slot styles only a soft `--espresso` glow behind the image.
- **Section 3's grid is authored for both states** — one column with the slot hidden, two
  columns with it shown. Both states were rendered and checked.
- **`.shot-slot[hidden]` must keep its explicit `display: none` rule.** `.shot-slot`'s
  `display: flex` is a class selector and outranks the UA's `[hidden]` rule; without the
  override a hidden slot still renders, as an empty flex row that `aspect-ratio` inflates into
  hundreds of pixels of dead space. This was a live defect during implementation.

**Replacing or adding screenshots:** crop off the simulator toolbar, keep the transparent
background, update `--shot-aspect` to the new dimensions, and re-check the §2 conditions.

---

## 9. Accessibility

- Landmarks `header` / `main` / `footer`; each section `aria-labelledby` its heading, keeping
  the pattern already used in `landing/index.html`.
- Exactly one `h1`. Heading levels never skip.
- Skip link to `#main` as the first focusable element.
- Nav disclosure is a real `<button>` with `aria-expanded` and `aria-controls`. Escape closes
  it and returns focus to the toggle. No focus trap — it is a disclosure, not a modal.
- Explicit `:focus-visible` ring in `--tan`, 2px, 2px offset. `outline: none` appears nowhere
  in the codebase.
- `prefers-reduced-motion: reduce` disables every reveal and transition.
- The section 6 SVG carries `role="img"`, `<title>`, `<desc>`, and its argument is fully stated
  in adjacent prose. Nothing on the page is visual-only.
- Colour never solely carries meaning.
- Target WCAG 2.1 AA: body text ≥ 4.5:1, large text and UI boundaries ≥ 3:1.

---

## 10. Responsive, JS, and verification

### Responsive

Fluid `clamp()` type keeps the breakpoint count low. Three, in ascending order:

- **720px** — outcome cards go 1 → 2 columns; `za-koga` blocks go stacked → side by side.
- **860px** — nav collapses to the disclosure button.
- **1100px** — outcome cards reach 4 columns.

Container caps at `1100px` with side padding scaling `--space-lg` → `--space-xl`. Verified at
360 / 768 / 1280 with no horizontal scroll at any width.

### Motion and depth

- **One authored moment.** The hero copy and device have a staggered rise-and-settle on an
  exponential ease-out; every other section shares a single quiet reveal. Scattering distinct
  entrances across sections is what makes motion read as noise.
- **Depth uses offset shadows, never haloes.** Both devices use
  `drop-shadow(0 Npx Mpx rgba(0,0,0,…))`, which follows the PNG's alpha and so traces the device
  rather than a bounding box. An earlier zero-offset espresso glow was decoration, not depth,
  and was removed.
- All of it collapses under `prefers-reduced-motion: reduce`.

### `main.js`

Roughly 40 lines, no dependencies, two responsibilities:

1. Nav disclosure — toggle, `aria-expanded`, Escape, outside-click close.
2. Reveal-on-scroll via `IntersectionObserver`, skipped entirely when the API is missing or
   `prefers-reduced-motion: reduce` matches.

**Reveal classes are added by JS, never present in the HTML.** If JS fails or is disabled,
content is visible rather than stuck invisible. The page renders completely with JS off.

### Verification

The repository has no web tooling and no test framework, and none is being introduced for a
static page. Verification is a checklist executed at implementation, not automated tests.

1. **Provenance** — every user-visible sentence has a row in §7. No exceptions.
2. **Forbidden content** — confirm the absence of: any quantified claim, testimonial, price,
   award, user count, company detail, physical address, social link, or third-party logo.
3. **Constraint 3** — confirm no duration or figure attached to shift closing.
4. **HTML validation** — W3C validator, zero errors.
5. **Contrast** — every foreground/background pair computed and the measured value recorded.
6. **Keyboard-only pass** — skip link, nav open/close, Escape, focus always visible.
7. **JS-disabled render** — page complete and readable.
8. **Widths** — 360 / 768 / 1280, no horizontal scroll.
9. **Slot states** — section 3 checked with the slot both hidden and un-hidden.
10. **`landing/` unmodified** — confirmed by diff.

---

## 11. Open question

**`CONTACT_EMAIL` has no confirmed value.** It is defined as a single constant so the page can
be built and reviewed without one, but a real address is required before the page is published.
The unverified `hello@baristrator.app` from `landing/index.html:157` is not an acceptable
default.

This does not block implementation.

---

## 12. Explicitly out of scope

Kept off the page, so that "a pitch, not a manual" is checkable rather than a matter of taste:

- System admin role, venue provisioning, adding managers
- Priprema po narudžbi (made-to-order items)
- Serving options and per-pour pricing
- The Zapisnici screen and log filtering
- The 5-tab manager shell and 4-tab employee shell
- Login, password recovery, forced password change
- Drag-to-reorder, search, filtering, sorting
- Flutter, Supabase, Realtime, RLS, Edge Functions, log retention
- iOS/Android version requirements and store availability
- Any screenshot of the app at launch (§8)
- Any change to `landing/`
