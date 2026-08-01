---
name: Baristrator
description: Inventory and shift control for cafés and bars
colors:
  espresso: "#8e6a55"
  espresso-tan: "#e7b48a"
  paper: "#f5f5f5"
  surface: "#ffffff"
  ink: "#202020"
  surface-dark: "#262626"
  bar-amber: "#f9a825"
  storage-blue: "#1e88e5"
  sell-green: "#2e7d32"
  material-slate: "#546e7a"
  danger-red: "#f44336"
  warning-orange: "#f57c00"
  correction-amber: "#ff8f00"
  muted-grey: "#9e9e9e"
typography:
  display:
    fontFamily: "system-ui, -apple-system, Roboto, 'Segoe UI', sans-serif"
    fontSize: "22px"
    fontWeight: 700
    lineHeight: 1.1
  title:
    fontFamily: "system-ui, -apple-system, Roboto, 'Segoe UI', sans-serif"
    fontSize: "16px"
    fontWeight: 700
    lineHeight: 1.2
  body:
    fontFamily: "system-ui, -apple-system, Roboto, 'Segoe UI', sans-serif"
    fontSize: "14px"
    fontWeight: 500
    lineHeight: 1.3
  label:
    fontFamily: "system-ui, -apple-system, Roboto, 'Segoe UI', sans-serif"
    fontSize: "12px"
    fontWeight: 600
    lineHeight: 1.0
    letterSpacing: "0.02em"
rounded:
  sm: "8px"
  md: "9px"
  lg: "12px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "24px"
components:
  card:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.lg}"
    padding: "16px"
  button-primary:
    backgroundColor: "{colors.espresso}"
    textColor: "{colors.surface}"
    rounded: "{rounded.lg}"
    padding: "12px 16px"
    height: "48px"
  segment-active-bar:
    backgroundColor: "{colors.bar-amber}"
    textColor: "{colors.ink}"
    rounded: "{rounded.md}"
    padding: "8px 14px"
  segment-active-sell:
    backgroundColor: "{colors.sell-green}"
    textColor: "{colors.surface}"
    rounded: "{rounded.md}"
    padding: "8px 14px"
  search-field:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.lg}"
    height: "48px"
    padding: "0 12px"
---

# Design System: Baristrator

## Overview

**Creative North Star: "The Back-Bar Ledger"**

Baristrator dresses a precise operator's ledger in the warmth of a café's back bar. The single brand note is an **espresso brown** (`#8e6a55`) generated as a Material seed, so every surface, state, and control is tonally related to coffee rather than to a generic blue. The result is calm and hospitable — cream-grey rooms, white cards, soft shadows — but it never forgets it is an accounting tool: numbers are bold, actions are color-coded by consequence, and the two physical worlds of a bar (**Šank** and **Skladište**) are always legible.

Density is *comfortable-operational*: cards breathe with 16px padding and 12px corners, controls stand a consistent 48px tall, and information is chunked so a manager or an employee can act mid-service with one thumb. Color is used as a functional language, not decoration — a small, fixed vocabulary of accents (amber, blue, green, slate, red) each carries a meaning and is never spent on ornament. Brand personality lives in the espresso seed and the coffee-motif header, not in loud fills.

This is an **Operate**-first system: scanability, consistency, and native mobile expectations outrank expression. Adapt the design language per platform (iOS/Android) rather than importing a web look.

**Key Characteristics:**
- One warm brand seed (espresso `#8e6a55`), everything else tonally derived
- Functional-color vocabulary: each accent means one thing
- 48px control height, 12px corners, soft low shadows
- Bar/Storage duality is a first-class, always-visible axis
- System typeface, numbers set bold and confident

## Colors

A warm, coffee-seeded neutral field carrying a small set of high-meaning functional accents.

### Primary
- **Espresso** (`#8e6a55`): the brand seed. Selected bottom-nav item, primary buttons, focus/active accents, and the source of the whole tonal `ColorScheme`. In dark mode its role is carried by the lighter **Espresso Tan** (`#e7b48a`).

### Secondary — the Location vocabulary
- **Bar Amber** (`#f9a825`): identity of **Šank** (bar). Fills the active location segment; dark text on top.
- **Storage Blue** (`#1e88e5`): identity of **Skladište** (storage). Fills the active location segment; white text.

### Tertiary — the Type & Event vocabulary
- **Sell Green** (`#2e7d32`): **Za prodaju** items; also the "add / delivery in" event.
- **Material Slate** (`#546e7a`): **Materijal** items — a calm, operational neutral distinct from Storage Blue.
- **Danger Red** (`#f44336`): remove / sale-out / destructive actions and errors.
- **Warning Orange** (`#f57c00`): low-stock and cautionary states.
- **Correction Amber** (`#ff8f00`): "Ispravi stanje" corrections — set apart from a normal sale.

### Neutral
- **Ink** (`#202020`): primary text on light; the dark-mode scaffold background.
- **Paper** (`#f5f5f5`): light scaffold background — a warm-leaning grey, never pure white.
- **Surface** (`#ffffff`) / **Surface Dark** (`#262626`): card fills.
- **Muted Grey** (`#9e9e9e`): secondary text, unselected controls, units, dividers.

### Named Rules
**The One-Meaning Rule.** Every accent maps to exactly one concept (amber = bar, blue = storage, green = sell/add, slate = material, red = remove, orange = warning, amber-dark = correction). Never reuse a functional color for decoration, and never introduce a second blue near Storage Blue.

**The Warm-Neutral Rule.** Backgrounds are warm greys, not pure white or cool grey. Pure `#ffffff` is reserved for cards sitting *on* Paper, to create the soft layered look.

## Typography

**Display / Body / Label Font:** the platform system typeface (SF on iOS, Roboto on Android) via `system-ui`. No custom brand font.

**Character:** neutral, legible, and unfussy — the type gets out of the way so numbers and color carry the meaning. Weight, not family, creates hierarchy.

### Hierarchy
- **Display / Venue title** (700, 22px, 1.1): the venue name in the header (e.g. "Bordeaux").
- **Title / Item name** (700, 16px, 1.2): the primary line of an item card.
- **Body** (500, 14–15px, 1.3): prices, descriptions, sheet copy, search text.
- **Label** (600, 12px, +0.02em): pill and segment labels, unit suffixes, meta.
- **Micro** (500, 10px): overflow/secondary meta (e.g. "Sakriveno").

### Named Rules
**The Bold-Number Rule.** Quantities and money are always the heaviest element in their card (700), because reading the number correctly is the job.

## Layout

Single-column mobile. A branded **collapsing app bar** carries the venue identity plus one pinned primary axis (the Šank/Skladište location toggle). Below it, a scrolling body opens with a **filter row** (the Za prodaju/Materijal segmented toggle + a collapsible search), then a vertical list of item cards. A fixed 5-tab **bottom navigation** (Početna · Total · Smjene · Zapisnici · Postavke) anchors the app.

Spacing rhythm is a 4-based scale — 4 / 8 / 12 / 16 / 24 — with **16px** as the default gutter and inter-card gap, and **48px** as the canonical interactive height (search, buttons, toggles, icon buttons all align to it). Content is padded 16px from screen edges.

## Elevation & Depth

A **soft, tonal-plus-shadow hybrid**: surfaces are distinguished first by tone (white cards on warm-grey Paper; `#262626` cards on `#202020` in dark), then lifted by a single low, diffuse shadow. Depth is gentle and ambient — nothing floats aggressively.

### Shadow Vocabulary
- **Card lift** (`box-shadow: 0 3px 6px rgba(0,0,0,0.05)` light / `0 3px 6px rgba(0,0,0,0.7)` dark): item cards and the search field.
- **Control lift** (`elevation: 2 → ~0 2px 4px rgba(0,0,0,0.15)`): pills, segmented toggles, icon buttons.

### Named Rules
**The Low-Lift Rule.** One soft shadow per surface, offset downward only. No stacked or colored glows except the brief accent glow under an *active* segment (`0 2px 6px` in that segment's own color at 40%).

## Shapes

Rounded and friendly, on a tight radius ladder: **12px** for cards, pills, fields, and buttons; **9px** for the thumb inside a segmented toggle; **8px** for small chips and icon tiles. Borders are hairline and low-contrast (divider grey at ~20% alpha); the active state is signalled by *fill*, not by a heavier border. No sharp corners anywhere.

## Components

### Buttons (AppButton)
- **Shape:** 12px corners, full-width in sheets, 48px tall.
- **Primary:** espresso fill, white text — commit actions.
- **Success / Cancel / Destructive variants:** green / neutral-grey / red fills, same geometry.
- **State:** subtle press feedback; disabled drops opacity.

### Segmented toggle (signature)
- A rounded 12px track (card color, elevation 2) holding equal or content-sized segments with a 9px thumb.
- The **active** segment fills with its functional color (amber/blue for location, green/slate for type), bold label, and a brief same-color glow; inactive segments are transparent with muted-grey label. 180ms ease on change. Used for the two primary axes.

### Chips / Pills
- Filter pills: card fill, 12px radius, small leading icon in its accent color, optional chevron; content-sized.
- Serving chips (liquids): orange-tinted `ChoiceChip`s, compact.

### Cards / Containers
- 12px corners, white (or `#262626`) fill on Paper, hairline divider border, **Card-lift** shadow, 16px internal padding.
- Item card = icon tile + name/price, then a quantity block and a single action control on one 48px row.

### Inputs / Fields (AppTextField / search)
- Card fill, 12px radius, hairline border, soft shadow, 48px tall; leading icon in espresso; focus deepens the border to espresso at 2px.

### Navigation
- Bottom nav, white/`#262626` bar, selected item in espresso (tan in dark), unselected grey; icon + label; 5 fixed tabs.

## Do's and Don'ts

### Do:
- **Do** derive new hues tonally from the espresso seed (`#8e6a55`) instead of introducing unrelated brand colors.
- **Do** keep every interactive element on the 48px height grid and 12px corner radius.
- **Do** signal the active state by filling with the element's functional color, per **The One-Meaning Rule**.
- **Do** set quantities and money as the boldest element in their card.
- **Do** keep both the bar and storage numbers legible whenever an item is shown.

### Don't:
- **Don't** spend a functional accent (amber/blue/green/slate/red) on decoration.
- **Don't** put a second blue next to Storage Blue, or reuse Bar Amber and Correction Amber interchangeably.
- **Don't** use pure white as a page background — Paper (`#f5f5f5`) is the warm floor; white is for cards.
- **Don't** stack heavy or colored shadows; one soft downward lift per surface (**The Low-Lift Rule**).
- **Don't** import a web/desktop density; this is a one-thumb, mid-service mobile tool.
