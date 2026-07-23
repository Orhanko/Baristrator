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

1. **Intent-first labels** (replacing accounting-term labels), used as the chooser row titles:
   - 📦 **"Prebrojao/la sam stvarno stanje"** → on-hand correction (`_onManagerStockCorrection`)
   - 🧾 **"Pogrešno evidentirana prodaja"** → sold-total correction (`_onManagerSellableSaleCorrection`)
   - 🕐 **"Početno stanje je bilo pogrešno"** → opening-snapshot correction (`_onManagerStartSnapshotCorrection`)

2. **Consequence text — already largely present.** The three correction *dialogs* already render a
   **live before → after preview** as the manager types (`… nakon ispravke`). The stock-correction
   dialog also already shows a plain-language consequence banner via the existing
   `CorrectionInfoBanner` widget (defined in `lib/widgets/correction_sheet_colors.dart`). **No new
   preview widget is built.** The only remaining Lever-1 work is:
   - Add the **existing** `CorrectionInfoBanner` to the **sale** and **snapshot** dialogs (which show
     before→after but lack the banner), with copy matching each operation's meaning:
     - Sale: *"Ispravlja koliko je ovog artikla prodano u aktivnoj smjeni. Mijenja prodani iznos smjene."*
     - Snapshot: *"Ispravlja početno stanje smjene. Trenutne zalihe na šanku se pomjeraju za istu razliku."*
   - Reuse the same short intent/effect copy as the one-line description under each chooser row.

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

New / changed:

1. **`lib/widgets/correction_chooser.dart`** (new) — an extracted, provider-free widget:
   a `CorrectionOption` value type (`{icon, color, title, description, onSelected}`) and a
   `showCorrectionChooser(context, {required itemName, required List<CorrectionOption> options})`
   bottom sheet that renders one row per option and calls `onSelected` on tap. Provider-free so it
   is unit-testable in isolation.
2. **`_showMoreOptionsModal`** (edit, `home_tab.dart`) — split content into a "RADNJE" group and a
   single "Ispravi stanje…" button; remove the inline three-correction button block and
   `_buildCorrectionOptionButtons`. Build the applicable `CorrectionOption` list from the three
   existing visibility booleans; if exactly one applies, invoke its handler directly (single-option
   shortcut), otherwise call `showCorrectionChooser`.
3. **Add existing `CorrectionInfoBanner`** to `manager_sale_correction_dialog.dart` and
   `shift_start_snapshot_correction_dialog.dart` with the copy from §3 Lever 1. No new widget; the
   stock dialog already has its banner and is untouched.

`_buildCorrectionOptionButtons` is removed (replaced by the chooser).

## 6. Error handling

Unchanged. The existing guards and messages remain the authority:
- Invalid quantity → existing SnackBar (`Unesite valjanu količinu…`).
- Negative-stock guard on snapshot correction → existing block + message.
- Inventory-sync failures after sale/snapshot correction → existing partial-success SnackBars.
- Blocking loader (`_runWithBlockingLoader`) around async work → unchanged.

The `CorrectionPreview` is display-only; it performs no writes and cannot introduce new failure modes.

## 7. Testing

- **Widget test — chooser rows & routing:** `showCorrectionChooser` renders one row per
  `CorrectionOption` (title + description text present), and tapping a row invokes that option's
  `onSelected` callback exactly once. Provider-free, so testable directly.
- **Widget test — banner present:** pumping `ManagerSaleCorrectionDialog` and
  `ShiftStartSnapshotCorrectionDialog` shows their new `CorrectionInfoBanner` copy.
- **Manual regression** (documented in the plan, run once): for a bar sellable during an active
  shift, the sheet shows "RADNJE" + a single "Ispravi stanje…" entry; the chooser lists the
  applicable corrections; single-option items skip the chooser; and each of the three corrections
  still produces the same DB effect and SnackBar outcome as before (semantics untouched). The sheet
  wiring itself is not unit-tested because it depends on `InventoryCubit`/`ShiftCubit`/`AuthCubit`
  providers; the testable logic lives in the extracted `correction_chooser.dart`.

## 8. Risks

- **Low.** No schema/data changes; underlying handlers reused verbatim. The change is presentation +
  a display-only preview widget. Main risk is string/localization accuracy (Bosnian) and matching
  existing dialog styling, both caught in review.
