# Manager Correction Flows — Clarity Redesign

**Date:** 2026-07-23
**Status:** Approved design, pending implementation plan
**Scope:** Manager Home tab (`app/baristrator/lib/screens/manager/tabs/home_tab.dart`) — the
per-item "more options" sheet during an active shift.
**Out of scope:** First-use / onboarding (separate spec, to follow this one).

---

## 1. Problem

During an active shift, tapping ⋮ on a **bar sellable item** opens a bottom sheet with up to
**six flat actions**, four of which change the item's quantity and three of which are named
"Ispravka…":

| Action (today) | Underlying effect | Recorded as |
|---|---|---|
| Edit number inline → Potvrdi | Changes on-hand | **A sale** |
| Ukloni zalihe (prodaja) | Removes stock | **A sale** |
| Ispravka prodaje | Adjusts the shift's *net sold* total | Sale adjustment |
| Ispravka zaliha | Adjusts *physical on-hand*, NOT a sale | Stock correction |
| Ispravka početnog stanja | Adjusts the *opening snapshot*; cascades to on-hand | Snapshot correction |

The three "Ispravka" buttons look nearly identical (differentiated mainly by icon colour) and are
named in accounting terms. A manager who just wants to say *"there are really 12 bottles, not 15"*
must first work out which of these mental models applies. This is the reported confusion.

## 2. Goals / Non-goals

**Goals**
- Make choosing the right correction obvious, without the manager needing the accounting model.
- Reduce the visual load of the item sheet.
- Keep the sheet's everyday operations (move / add / remove-sell) exactly as they behave today.

**Non-goals**
- **No** removal or merging of the three correction operations — all three are genuinely needed
  and are kept, with identical underlying behaviour.
- No database/schema changes.
- No change to employee-facing screens.
- No onboarding work (separate spec).

## 3. Design

Two independent levers. Lever 1 is the core clarity win; Lever 2 is the surfacing structure.

### Lever 1 — Reframe by intent + show consequences (applies to all three corrections)

1. **Intent-first labels** (replacing accounting-term labels):
   - 📦 **"Prebrojao/la sam stvarno stanje"** → on-hand correction (`_onManagerStockCorrection`)
   - 🧾 **"Pogrešno evidentirana prodaja"** → sold-total correction (`_onManagerSellableSaleCorrection`)
   - 🕐 **"Početno stanje je bilo pogrešno"** → opening-snapshot correction (`_onManagerStartSnapshotCorrection`)

2. **Before → after preview + consequence line** in every correction dialog. As the manager types
   the corrected value, the dialog shows the number moving and one plain-language line stating what
   it does and does not touch. Examples:
   - On-hand: `Stanje: 15 → 12 (−3)` · *"Ne bilježi se kao prodaja. Samo ispravlja zalihe."*
   - Sold total: `Prodano: 8 → 6 (−2)` · shows KM impact · *"Mijenja prodani iznos ove smjene."*
   - Opening: `Početno: 15 → 12 (−3)` · *"Mijenja početno stanje smjene i trenutne zalihe za istu razliku."*

### Lever 2 — One correction door + calmer sheet (the "A + light-C" blend)

**Sheet restructure.** Group the sheet into everyday operations and a single correction entry:

```
🍸  Jack Daniel's                     na šanku: 15
RADNJE
  →  Premjesti u skladište
  +  Dodaj zalihe (nabavka)
  −  Ukloni zalihe (prodaja)
────────────────────────────────
  ✎  Ispravi stanje…
```

Everyday buttons drop from 6 → 4 + 1. The three corrections no longer appear at the top level.

**Guided chooser.** Tapping "Ispravi stanje…" opens a chooser listing only the corrections that are
currently applicable (see §4 visibility). Each row = icon + intent label + one example line + a
"Mijenja: …" line naming what it affects. Selecting a row opens that correction's existing dialog.

**Single-option shortcut.** If exactly one correction is applicable for the item, skip the chooser
and open that correction's dialog directly (no one-option menu).

**No power-user shortcut / no long-press jump** — one path for everyone; the extra tap is accepted.

## 4. Behaviour & visibility (unchanged semantics)

The "Ispravi stanje…" entry and each chooser row use the **existing** visibility predicates, so
*when* corrections are offered does not change — only *how* they are presented:

- `_stockCorrectionVisibleForItem` → 📦 row
- `_saleCorrectionVisibleForItem` → 🧾 row
- `_startSnapshotCorrectionVisibleForItem` → 🕐 row

All three require: sellable list · manager (not employee) · **active shift** · **bar** location ·
a sellable item with a price (or, for liquids, a selected serving with size & price > 0). Outside an
active shift, no corrections are shown and the "Ispravi stanje…" entry does not appear — identical
to today. The three underlying handlers (`_onManagerStockCorrection`,
`_onManagerSellableSaleCorrection`, `_onManagerStartSnapshotCorrection`) are called unchanged.

## 5. Components

New / changed, all within the manager Home tab area:

1. **`_showMoreOptionsModal`** (edit) — split content into a "RADNJE" group and a single
   "Ispravi stanje…" button; remove the inline three-correction button block.
2. **Correction chooser** (new) — a bottom sheet (`_showCorrectionChooser`) that takes the item +
   the three visibility booleans and renders the applicable intent rows; routes each to its existing
   handler. Applies the single-option shortcut.
3. **`CorrectionPreview` widget** (new, shared) — renders `before → after (Δ)` plus the
   consequence line. Integrated into the three existing correction dialogs
   (`showInventoryStockCorrectionDialog`, `showManagerSaleCorrectionDialog`,
   `showShiftStartSnapshotCorrectionDialog`), recomputing live from the entered value.
4. **Labels/strings** — the three intent strings and the per-row example/effect lines.

`_buildCorrectionOptionButtons` is removed (replaced by the chooser).

## 6. Error handling

Unchanged. The existing guards and messages remain the authority:
- Invalid quantity → existing SnackBar (`Unesite valjanu količinu…`).
- Negative-stock guard on snapshot correction → existing block + message.
- Inventory-sync failures after sale/snapshot correction → existing partial-success SnackBars.
- Blocking loader (`_runWithBlockingLoader`) around async work → unchanged.

The `CorrectionPreview` is display-only; it performs no writes and cannot introduce new failure modes.

## 7. Testing

- **Widget test — chooser routing:** given the three visibility booleans, the chooser shows the
  correct subset of rows, and tapping each invokes the matching handler.
- **Widget test — single-option shortcut:** exactly one applicable correction opens its dialog
  directly, with no chooser rendered.
- **Widget test — sheet grouping:** the item sheet shows the "RADNJE" group and one "Ispravi
  stanje…" entry (not three correction buttons) for a bar sellable during an active shift.
- **Unit test — preview computation:** `CorrectionPreview` derives `after` and `Δ` correctly for
  integer and decimal inputs, and selects the right consequence line per correction type.
- **Manual regression:** each of the three corrections still produces the same DB effect and
  SnackBar outcome as before (semantics untouched).

## 8. Risks

- **Low.** No schema/data changes; underlying handlers reused verbatim. The change is presentation +
  a display-only preview widget. Main risk is string/localization accuracy (Bosnian) and matching
  existing dialog styling, both caught in review.
