# Unify Quantity Formatting — Display Consistency Fix

**Date:** 2026-07-25
**Status:** Approved design, pending implementation plan
**Scope:** Quantity *display* formatting across the Flutter app (`app/baristrator/lib/`).
**Out of scope:** Price/currency (KM) formatting; any data, schema, or business-logic change.

---

## 1. Problem

The same inventory item renders two different quantities on two screens.

Reported: **Medovača** shows `0.65` on **Početna** but `0.7` on **Ukupno stanje**.

Both screens read the identical `InventoryItem.quantity` value from the identical
`InventoryCubit`. The stored value is `0.65`. Only the rendering differs:

| Screen | Code | Rule | Renders |
|---|---|---|---|
| Početna | `home_tab.dart:1893` | `toStringAsFixed(q % 1 == 0 ? 0 : 2)` | `0.65` |
| Ukupno stanje | `stock_overview.dart:186-188` | `total.toStringAsFixed(1)` | `0.7` |

`0.65.toStringAsFixed(1)` rounds half-up to `"0.7"`.

There is a **second, unreported instance of the same bug on the same screen**: the green/blue
Šank/Skladište badges use `CombinedLocationBadge._format` (`stock_overview.dart:315-316`), also
hardcoded to 1 decimal.

**`stock_overview.dart` is the sole outlier.** The other **30 quantity-display sites across 7
files** all use the `v % 1 == 0 ? 0 : 2` idiom — but by copy-paste, not by a shared rule, which is
how the drift became possible.

| File | Idiom sites |
|---|---|
| `screens/manager/tabs/home_tab.dart` | 22 |
| `widgets/inventory_stock_correction_dialog.dart` | 2 |
| `widgets/shift_start_snapshot_correction_dialog.dart` | 2 |
| `widgets/manager_sale_correction_dialog.dart` | 1 |
| `widgets/quantity_stepper_field.dart` | 1 |
| `screens/manager/tabs/add_inventory_item_form.dart` | 1 |
| `utils/sale_correction_inventory_sync.dart` | 1 |

## 2. Goals / Non-goals

**Goals**
- A quantity renders identically on every screen that shows it.
- One definition of the formatting rule, so this class of drift cannot recur.
- Regression coverage pinning the reported case.

**Non-goals**
- No change to stored values, parsing, rounding of *computed* results, or business logic.
- No change to price/currency formatting.
- No redesign of either screen.
- No unrelated refactoring of `home_tab.dart` (it is oversized at 3654 lines, but that is a
  separate concern from this fix).

## 3. Design

### 3.1 New unit: `lib/utils/format_quantity.dart`

```dart
/// Formats an inventory quantity for display: whole numbers render bare
/// (12, not 12.00), fractional values to at most 2 decimals.
String formatQuantity(double value) {
  assert(value.isFinite, 'formatQuantity got a non-finite quantity: $value');
  final fixed = value.toStringAsFixed(2);
  // Drop trailing zeros, then a bare decimal point: 12.00 -> 12, 0.70 -> 0.7.
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}
```

> **Correction (during implementation).** The first draft of this block used the
> existing app idiom `toStringAsFixed(v % 1 == 0 ? 0 : 2)`, which renders `0.7` as `"0.70"` and so
> contradicted the rule table above. The table is authoritative: trailing zeros are trimmed.
> Consequence beyond §3.3 — sites already on the old idiom change from `0.70` to `0.7`.

- **What it does:** turns a quantity into its display string.
- **How you use it:** `formatQuantity(item.quantity)`.
- **What it depends on:** nothing. Pure, no imports, no Flutter dependency.

Placed beside the existing `utils/parse_decimal_input.dart`, forming a symmetric pair: that one
reads user input, this one writes it back out.

Chosen rule (`0.65 → "0.65"`, `0.7 → "0.7"`, `12.0 → "12"`, `1.333 → "1.33"`) is what every
quantity site in the app already does *except* `stock_overview.dart`. The fix makes the outlier
conform rather than introducing a new convention.

### 3.2 Call-site migration

| File | Sites | Action |
|---|---|---|
| `screens/manager/widgets/stock_overview.dart` | 2 | **The reported bug.** `totalStr` (:186-188) and `CombinedLocationBadge._format` (:315-316) |
| `screens/manager/tabs/home_tab.dart` | 22 + `:963` | Replace idiom (see 3.3 for `:963`) |
| `screens/manager/tabs/settings_tab.dart` | `_formatNumber` (:2051-2055) | Delete method, call helper at :2024, :2029 (stock-warning thresholds) |
| `widgets/inventory_stock_correction_dialog.dart` | 2 | Replace idiom |
| `widgets/shift_start_snapshot_correction_dialog.dart` | 2 | Replace idiom |
| `widgets/manager_sale_correction_dialog.dart` | 1 | Replace idiom |
| ~~`widgets/quantity_stepper_field.dart`~~ | 1 | **Excluded — see §3.4b** |
| `screens/manager/tabs/add_inventory_item_form.dart` | 1 | Replace idiom |
| `utils/sale_correction_inventory_sync.dart` | 1 | Replace idiom |

### 3.3 One intentional behaviour change

`home_tab.dart:963` currently uses a bare `toStringAsFixed(2)` in the negative-stock warning
message, so a whole number renders as `3.00`. Migrating it to `formatQuantity` renders `3`.
This is intended — it aligns the message with every other quantity in the app.

### 3.4 Explicitly excluded — prices, not quantities

These stay on fixed 2-decimal currency formatting (`3.50 KM`, never `3.5 KM`):

- `home_tab.dart:1767`, `:1787`, `:1815`
- `settings_tab.dart:2815`, `:2820`
- `settings_tab._formatNum` (:2974-2975) — despite having logic identical to `formatQuantity`,
  it formats prices into text controllers at :2956 and :2960. Left untouched so the
  quantity/price boundary stays legible.

The helper is named `formatQuantity`, not `formatNumber`, to keep this boundary enforceable by
reading the call site.

### 3.4b Also excluded — `formatQuantityValue` (found during implementation)

`quantity_stepper_field.dart:157` matches the idiom textually but is a **different rule**:

```dart
String formatQuantityValue(double value, double stepQty) =>
    value.toStringAsFixed(stepQty % 1 == 0 ? 0 : 2);
```

Precision comes from the **step**, not the value. That is deliberate: with `stepQty = 0.25` the
field reads `0.25 → 0.50 → 0.75 → 1.00`, so the digit count stays fixed as the user taps +/−.
Under `formatQuantity` it would read `0.25 → 0.5 → 0.75 → 1`, jittering on every tap.

All 8 of its callers write into a `TextEditingController` — it formats *input*, not display.
Left unchanged.

### 3.5 One layout guard

Widening 1→2 decimals lengthens the total-badge string. It renders in a **fixed 76px box** at
`headlineMedium` (Material 3 default 28px, `w800`) with `overflow: TextOverflow.ellipsis`
(`stock_overview.dart:262-281`). `0.65` fits; `123.45` would clip to `123.4…`, and accessibility
text scaling clips much sooner.

Wrap the value `Text` in `FittedBox(fit: BoxFit.scaleDown)` — the same guard `home_tab.dart:1876`
already applies to its own quantity display. Existing pattern, not a new one.

This guard ships **without a dedicated test**. Ellipsis is silent in Flutter — it raises no
exception and `find.text` matches the widget's data whether or not it was clipped — so any test
here would pass identically with and without the fix, which is test theatre. The three existing
`StockOverviewTile` tests cover the rendering path.

## 4. Data flow

Unchanged. `InventoryCubit` → `InventoryState.items` → screen widget → `formatQuantity` → `Text`.
The helper is the last step before rendering and never feeds back into stored or computed values.

## 5. Error handling

`formatQuantity` is a pure function over a non-nullable `double`, so there is no failure mode to
recover from. One edge deserves a note rather than a guard:

Non-finite input is not structurally impossible. Quantities reach the UI from a numeric DB column
(always finite) or from `tryParseDecimalInput`, which delegates to `double.tryParse` — and
`double.tryParse('Infinity')` returns infinity rather than null. Should infinity ever arrive,
`value.toInt()` throws `UnsupportedError`.

This exposure is **pre-existing and unchanged** — `settings_tab._formatNumber:2053` has the same
`toInt()` call today. Centralising the rule does not widen it, and it is reachable only via a
numeric text field that already restricts input.

The helper therefore carries an `assert(value.isFinite, …)`: loud in debug where such a value
would signal a real data bug, stripped in release where behaviour stays exactly as today. A
silent fallback (e.g. returning `'0'`) is deliberately rejected — it would mask a bad quantity as
a plausible one on a stock screen.

## 6. Testing

`test/` currently contains only `widget_test.dart`; none of this code is covered.

**`test/utils/format_quantity_test.dart`** — table-driven unit test:

| Input | Expected |
|---|---|
| `0.65` | `"0.65"` |
| `0.7` | `"0.7"` |
| `12.0` | `"12"` |
| `1.333` | `"1.33"` |
| `0.0` | `"0"` |
| `-0.65` | `"-0.65"` |

Plus one case for §5: `formatQuantity(double.infinity)` throws `AssertionError` under test (tests
run in debug, where asserts are live).

**`test/screens/manager/widgets/stock_overview_test.dart`** — regression test pinning the report:
pump a `StockOverviewTile` with `barQuantity: 0.65, storageQuantity: 0, total: 0.65`, assert
`find.text('0.65')` matches and `find.text('0.7')` finds nothing. **This test fails on current
`main`** and is the one that would have caught the drift.

TDD order: write both tests → confirm they fail → add helper → migrate call sites → confirm green.

## 7. Risk

Low. The change is mechanical and confined to how existing values are painted — no data, no
arithmetic, no business logic. The intended visible effect is that fractional quantities gain a
second decimal wherever they appear.

Residual risks, both addressed above: longer strings in fixed-width containers (§3.5), and
accidentally catching a price site (§3.4).
