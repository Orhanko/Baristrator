# Manager Correction Flows — Clarity Redesign · Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the three near-identical "Ispravka…" buttons in the manager item sheet with one "Ispravi stanje…" entry that opens a guided, plain-language chooser, and add the existing consequence banner to the two correction dialogs that lack it.

**Architecture:** Extract a provider-free `correction_chooser.dart` widget (a `CorrectionOption` value type + `CorrectionChooserSheet` + `showCorrectionChooser`), so the chooser is unit-testable in isolation. Wire it into `home_tab.dart`'s `_showMoreOptionsModal`, reusing the three existing visibility booleans and the three existing handler methods unchanged. Add the existing `CorrectionInfoBanner` widget to the sale and snapshot dialogs. No schema, cubit, or handler-logic changes.

**Tech Stack:** Flutter (Dart, `>=3.0.0 <4.0.0`), `flutter_test` for widget tests. Existing widgets reused: `showAppModalBottomSheet` (`lib/widgets/app_modal_bottom_sheet.dart`), `CorrectionInfoBanner` (`lib/widgets/correction_sheet_colors.dart`), `_buildOptionButton` pattern.

## Global Constraints

- **App working directory for all commands:** `/Users/orhanpojskic/Documents/Baristrator/app/baristrator`. Run tests with `flutter test` from there.
- **Repo root for git:** `/Users/orhanpojskic/Documents/Baristrator`. Commit after every task.
- **All user-facing copy is Bosnian**, using the exact strings in this plan. Do not translate or paraphrase.
- **New files use `Color.withValues(alpha: …)`** (not the deprecated `withOpacity`), matching the newer correction-dialog files.
- **No changes** to: DB migrations, cubits, the three `_onManager*Correction` handlers, employee screens, or the stock-correction dialog (it already has its banner).
- **Correction semantics and visibility are unchanged** — only the presentation of the *choice* changes. The chooser is fed by the existing `_saleCorrectionVisibleForItem` / `_startSnapshotCorrectionVisibleForItem` / `_stockCorrectionVisibleForItem` predicates.
- **Copy strings (verbatim):**
  - Chooser header: `Ispravi stanje — <itemName>` ; sub-prompt: `Šta želite ispraviti?`
  - Row — on-hand: title `Prebrojao/la sam stvarno stanje` · desc `Fizički sam izbrojao — na šanku je druga količina. Ne bilježi se kao prodaja.`
  - Row — sale: title `Pogrešno evidentirana prodaja` · desc `Prodano je više ili manje nego što je zabilježeno u ovoj smjeni.`
  - Row — snapshot: title `Početno stanje je bilo pogrešno` · desc `Količina na otvaranju smjene nije bila tačna.`
  - Sheet entry button label: `Ispravi stanje…`
  - Sale dialog banner: `Ispravlja koliko je ovog artikla prodano u aktivnoj smjeni. Mijenja prodani iznos smjene.`
  - Snapshot dialog banner: `Ispravlja početno stanje smjene. Trenutne zalihe na šanku se pomjeraju za istu razliku.`

---

## File Structure

- **Create** `lib/widgets/correction_chooser.dart` — `CorrectionOption`, `CorrectionChooserSheet` (testable content), `showCorrectionChooser` (thin wrapper over `showAppModalBottomSheet`).
- **Create** `test/widgets/correction_chooser_test.dart` — chooser rendering + routing tests.
- **Create** `test/widgets/correction_dialog_banner_test.dart` — banner-present tests for the two dialogs.
- **Modify** `lib/widgets/manager_sale_correction_dialog.dart` — add `CorrectionInfoBanner` after the header.
- **Modify** `lib/widgets/shift_start_snapshot_correction_dialog.dart` — add `CorrectionInfoBanner` after the header.
- **Modify** `lib/screens/manager/tabs/home_tab.dart` — replace the three-correction block with one "Ispravi stanje…" entry + a new `_openCorrectionFlow` method; delete `_buildCorrectionOptionButtons`; add import.

---

## Task 1: Extract the provider-free correction chooser

**Files:**
- Create: `app/baristrator/lib/widgets/correction_chooser.dart`
- Test: `app/baristrator/test/widgets/correction_chooser_test.dart`

**Interfaces:**
- Produces:
  - `class CorrectionOption { final IconData icon; final Color color; final String title; final String description; final VoidCallback onSelected; const CorrectionOption({required ...}); }`
  - `class CorrectionChooserSheet extends StatelessWidget` with `{required String itemName, required List<CorrectionOption> options}`
  - `Future<void> showCorrectionChooser(BuildContext context, {required String itemName, required List<CorrectionOption> options})`

- [ ] **Step 1: Write the failing test**

Create `app/baristrator/test/widgets/correction_chooser_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/correction_chooser.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  CorrectionOption opt(String title, String desc, VoidCallback onTap) =>
      CorrectionOption(
        icon: Icons.edit_outlined,
        color: Colors.amber,
        title: title,
        description: desc,
        onSelected: onTap,
      );

  testWidgets('renders header, prompt, and one row per option', (tester) async {
    await tester.pumpWidget(wrap(CorrectionChooserSheet(
      itemName: "Jack Daniel's",
      options: [
        opt('Prebrojao/la sam stvarno stanje', 'Fizički sam izbrojao.', () {}),
        opt('Pogrešno evidentirana prodaja', 'Prodano drugačije.', () {}),
      ],
    )));

    expect(find.textContaining("Jack Daniel's"), findsOneWidget);
    expect(find.text('Šta želite ispraviti?'), findsOneWidget);
    expect(find.text('Prebrojao/la sam stvarno stanje'), findsOneWidget);
    expect(find.text('Pogrešno evidentirana prodaja'), findsOneWidget);
    expect(find.text('Fizički sam izbrojao.'), findsOneWidget);
  });

  testWidgets('tapping a row invokes only that option callback', (tester) async {
    var stock = 0;
    var sale = 0;
    await tester.pumpWidget(wrap(CorrectionChooserSheet(
      itemName: 'Cola',
      options: [
        opt('Prebrojao/la sam stvarno stanje', 'x', () => stock++),
        opt('Pogrešno evidentirana prodaja', 'y', () => sale++),
      ],
    )));

    await tester.tap(find.text('Pogrešno evidentirana prodaja'));
    await tester.pumpAndSettle();

    expect(sale, 1);
    expect(stock, 0);
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `cd /Users/orhanpojskic/Documents/Baristrator/app/baristrator && flutter test test/widgets/correction_chooser_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:baristrator/widgets/correction_chooser.dart'` (file not yet created).

- [ ] **Step 3: Write the implementation**

Create `app/baristrator/lib/widgets/correction_chooser.dart`:

```dart
import 'package:flutter/material.dart';
import 'app_modal_bottom_sheet.dart';

/// One selectable correction shown in the "Ispravi stanje" chooser.
class CorrectionOption {
  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final VoidCallback onSelected;

  const CorrectionOption({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.onSelected,
  });
}

/// Provider-free content of the correction chooser. Public so it can be
/// pumped directly in widget tests without any cubit/provider ancestor.
class CorrectionChooserSheet extends StatelessWidget {
  final String itemName;
  final List<CorrectionOption> options;

  const CorrectionChooserSheet({
    super.key,
    required this.itemName,
    required this.options,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.edit_outlined,
                    color: theme.colorScheme.primary, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Ispravi stanje — $itemName',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Šta želite ispraviti?',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodyMedium?.color
                    ?.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _CorrectionOptionCard(option: options[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _CorrectionOptionCard extends StatelessWidget {
  final CorrectionOption option;

  const _CorrectionOptionCard({required this.option});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: option.onSelected,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: option.color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: option.color.withValues(alpha: 0.3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(option.icon, color: option.color, size: 24),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: option.color,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      option.description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.textTheme.bodySmall?.color
                            ?.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: option.color),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the correction chooser as an app bottom sheet. Each option first
/// dismisses the chooser, then runs its action (which opens its own dialog).
Future<void> showCorrectionChooser(
  BuildContext context, {
  required String itemName,
  required List<CorrectionOption> options,
}) {
  return showAppModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => CorrectionChooserSheet(
      itemName: itemName,
      options: options
          .map(
            (o) => CorrectionOption(
              icon: o.icon,
              color: o.color,
              title: o.title,
              description: o.description,
              onSelected: () {
                Navigator.of(sheetContext).pop();
                o.onSelected();
              },
            ),
          )
          .toList(),
    ),
  );
}
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `cd /Users/orhanpojskic/Documents/Baristrator/app/baristrator && flutter test test/widgets/correction_chooser_test.dart`
Expected: PASS (2 tests).

- [ ] **Step 5: Commit**

```bash
cd /Users/orhanpojskic/Documents/Baristrator
git add app/baristrator/lib/widgets/correction_chooser.dart app/baristrator/test/widgets/correction_chooser_test.dart
git commit -m "feat(manager): add provider-free correction chooser widget"
```

---

## Task 2: Add the consequence banner to the sale and snapshot dialogs

**Files:**
- Modify: `app/baristrator/lib/widgets/manager_sale_correction_dialog.dart` (after the header block, ≈ line 224)
- Modify: `app/baristrator/lib/widgets/shift_start_snapshot_correction_dialog.dart` (after the header block, ≈ line 204)
- Test: `app/baristrator/test/widgets/correction_dialog_banner_test.dart`

**Interfaces:**
- Consumes: existing `CorrectionInfoBanner` (already exported by `correction_sheet_colors.dart`, which both dialogs already import). Constructor: `const CorrectionInfoBanner({required String message})`.
- Produces: nothing new; behaviour of the dialogs is otherwise unchanged.

- [ ] **Step 1: Write the failing test**

Create `app/baristrator/test/widgets/correction_dialog_banner_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/manager_sale_correction_dialog.dart';
import 'package:baristrator/widgets/shift_start_snapshot_correction_dialog.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('sale correction dialog shows its consequence banner',
      (tester) async {
    await tester.pumpWidget(wrap(const ManagerSaleCorrectionDialog(
      itemName: 'Cola',
      price: 2.5,
      unit: 'kom',
      currentNetSold: 8,
      barStockUnit: 'kom',
    )));

    expect(find.textContaining('Mijenja prodani iznos smjene'), findsOneWidget);
  });

  testWidgets('snapshot correction dialog shows its consequence banner',
      (tester) async {
    await tester.pumpWidget(wrap(const ShiftStartSnapshotCorrectionDialog(
      itemName: 'Cola',
      unit: 'kom',
      currentStartQuantity: 15,
      currentBarStockQuantity: 5,
    )));

    expect(
      find.textContaining('Trenutne zalihe na šanku se pomjeraju'),
      findsOneWidget,
    );
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `cd /Users/orhanpojskic/Documents/Baristrator/app/baristrator && flutter test test/widgets/correction_dialog_banner_test.dart`
Expected: FAIL — both `expect(... findsOneWidget)` fail with "Found 0 widgets" (banners not present yet). (If a constructor mismatch error appears instead, fix the test's constructor args to match the signatures in the Interfaces block — they are verified correct as written.)

- [ ] **Step 3a: Add the banner to the sale dialog**

In `manager_sale_correction_dialog.dart`, inside `build`, locate the header `Row(...)` that renders `widget.itemName`, immediately followed by `const SizedBox(height: 16),` (≈ line 224). Insert the banner and a spacer right after that `SizedBox`:

```dart
              const SizedBox(height: 16),
              const CorrectionInfoBanner(
                message:
                    'Ispravlja koliko je ovog artikla prodano u aktivnoj smjeni. '
                    'Mijenja prodani iznos smjene.',
              ),
              const SizedBox(height: 16),
```

(The first `const SizedBox(height: 16),` is the existing line; the two lines that follow it are new.)

- [ ] **Step 3b: Add the banner to the snapshot dialog**

In `shift_start_snapshot_correction_dialog.dart`, inside `build`, locate the header `Row(...)` rendering `widget.itemName`, immediately followed by `const SizedBox(height: 16),` (≈ line 204). Insert right after that `SizedBox`:

```dart
              const SizedBox(height: 16),
              const CorrectionInfoBanner(
                message:
                    'Ispravlja početno stanje smjene. '
                    'Trenutne zalihe na šanku se pomjeraju za istu razliku.',
              ),
              const SizedBox(height: 16),
```

(Again, the first `const SizedBox(height: 16),` is existing; the following two lines are new.)

- [ ] **Step 4: Run the test to verify it passes**

Run: `cd /Users/orhanpojskic/Documents/Baristrator/app/baristrator && flutter test test/widgets/correction_dialog_banner_test.dart`
Expected: PASS (2 tests).

- [ ] **Step 5: Commit**

```bash
cd /Users/orhanpojskic/Documents/Baristrator
git add app/baristrator/lib/widgets/manager_sale_correction_dialog.dart \
        app/baristrator/lib/widgets/shift_start_snapshot_correction_dialog.dart \
        app/baristrator/test/widgets/correction_dialog_banner_test.dart
git commit -m "feat(manager): add consequence banner to sale and snapshot correction dialogs"
```

---

## Task 3: Wire the chooser into the item sheet; remove the three correction buttons

**Files:**
- Modify: `app/baristrator/lib/screens/manager/tabs/home_tab.dart`
  - Add import near the other `../../../widgets/...` imports (≈ line 26).
  - Replace the correction block inside `_showMoreOptionsModal` (≈ lines 2280–2290).
  - Add new method `_openCorrectionFlow`.
  - Delete `_buildCorrectionOptionButtons` (≈ lines 2299–2367).

**Interfaces:**
- Consumes: `CorrectionOption`, `showCorrectionChooser` from Task 1; the existing methods `_onManagerStockCorrection`, `_onManagerSellableSaleCorrection`, `_onManagerStartSnapshotCorrection`, and the booleans `showStockCorrection` / `showSaleCorrection` / `showStartSnapshotCorrection` already computed in `_showMoreOptionsModal`.
- Produces: no new public interface (private wiring only).

- [ ] **Step 1: Add the import**

Near the top of `home_tab.dart`, with the other widget imports (e.g. just after `import '../../../widgets/app_modal_bottom_sheet.dart';`):

```dart
import '../../../widgets/correction_chooser.dart';
```

- [ ] **Step 2: Replace the correction block in `_showMoreOptionsModal`**

Find this existing block (≈ lines 2280–2290):

```dart
              if (showStockCorrection ||
                  showSaleCorrection ||
                  showStartSnapshotCorrection)
                _buildCorrectionOptionButtons(
                  modalContext: modalContext,
                  originalContext: originalContext,
                  item: item,
                  showStockCorrection: showStockCorrection,
                  showSaleCorrection: showSaleCorrection,
                  showStartSnapshotCorrection: showStartSnapshotCorrection,
                ),
```

Replace it with a single grouped "Ispravi stanje…" entry:

```dart
              if (showStockCorrection ||
                  showSaleCorrection ||
                  showStartSnapshotCorrection) ...[
                const SizedBox(height: 24),
                Divider(
                  color: Theme.of(modalContext)
                      .dividerColor
                      .withValues(alpha: 0.5),
                ),
                const SizedBox(height: 12),
                _buildOptionButton(
                  context: modalContext,
                  label: 'Ispravi stanje…',
                  icon: Icons.edit_outlined,
                  color: Colors.amber.shade800,
                  onTap: () {
                    Navigator.pop(modalContext);
                    _openCorrectionFlow(
                      originalContext,
                      item,
                      showStockCorrection: showStockCorrection,
                      showSaleCorrection: showSaleCorrection,
                      showStartSnapshotCorrection: showStartSnapshotCorrection,
                    );
                  },
                ),
              ],
```

- [ ] **Step 3: Add the `_openCorrectionFlow` method**

Add this method immediately after `_showMoreOptionsModal` (i.e. where `_buildCorrectionOptionButtons` used to begin). It builds the applicable options and applies the single-option shortcut:

```dart
  void _openCorrectionFlow(
    BuildContext context,
    InventoryItem item, {
    required bool showStockCorrection,
    required bool showSaleCorrection,
    required bool showStartSnapshotCorrection,
  }) {
    final options = <CorrectionOption>[
      if (showStockCorrection)
        CorrectionOption(
          icon: Icons.inventory_2_outlined,
          color: Colors.amber.shade800,
          title: 'Prebrojao/la sam stvarno stanje',
          description:
              'Fizički sam izbrojao — na šanku je druga količina. '
              'Ne bilježi se kao prodaja.',
          onSelected: () => _onManagerStockCorrection(context, item),
        ),
      if (showSaleCorrection)
        CorrectionOption(
          icon: Icons.edit_note,
          color: Colors.orange,
          title: 'Pogrešno evidentirana prodaja',
          description:
              'Prodano je više ili manje nego što je radnik zabilježio u aktivnoj smjeni.',
          onSelected: () => _onManagerSellableSaleCorrection(context, item),
        ),
      if (showStartSnapshotCorrection)
        CorrectionOption(
          icon: Icons.history_toggle_off,
          color: Colors.purple,
          title: 'Početno stanje je bilo pogrešno',
          description: 'Količina na otvaranju smjene nije bila tačna.',
          onSelected: () => _onManagerStartSnapshotCorrection(context, item),
        ),
    ];

    if (options.length == 1) {
      // Single-option shortcut: no point showing a one-row chooser.
      options.first.onSelected();
      return;
    }
    showCorrectionChooser(context, itemName: item.name, options: options);
  }
```

- [ ] **Step 4: Delete `_buildCorrectionOptionButtons`**

Remove the entire `Widget _buildCorrectionOptionButtons({...}) { ... }` method (≈ lines 2299–2367 in the original file). It is no longer referenced.

- [ ] **Step 5: Verify it compiles cleanly**

Run: `cd /Users/orhanpojskic/Documents/Baristrator/app/baristrator && flutter analyze lib/screens/manager/tabs/home_tab.dart lib/widgets/correction_chooser.dart`
Expected: `No issues found!` (or only pre-existing warnings unrelated to these files). In particular there must be **no** "The method '_buildCorrectionOptionButtons' isn't used" and **no** unresolved-reference errors.

- [ ] **Step 6: Run the full test suite**

Run: `cd /Users/orhanpojskic/Documents/Baristrator/app/baristrator && flutter test`
Expected: PASS — the existing smoke test plus the 4 new tests from Tasks 1–2.

- [ ] **Step 7: Manual regression (run once, record result)**

Because the sheet depends on `InventoryCubit`/`ShiftCubit`/`AuthCubit` providers, it is verified manually rather than by unit test. Launch the app (`flutter run`), log in as a manager, open a venue, **start a shift**, then on a **bar sellable** item open the ⋮ sheet and confirm:
  1. The sheet shows the everyday actions (Premjesti / Dodaj / Ukloni) followed by a single **"Ispravi stanje…"** entry — **not** three separate "Ispravka…" buttons.
  2. Tapping "Ispravi stanje…" opens the chooser listing the applicable corrections, each with its title + description.
  3. Selecting each row opens the correct existing dialog and the correction still applies with the same result SnackBar as before.
  4. The sale and snapshot dialogs now show their consequence banner at the top.
  5. On an item where only one correction is applicable, "Ispravi stanje…" opens that dialog directly (no chooser).
  6. Outside an active shift, no "Ispravi stanje…" entry appears (unchanged behaviour).

- [ ] **Step 8: Commit**

```bash
cd /Users/orhanpojskic/Documents/Baristrator
git add app/baristrator/lib/screens/manager/tabs/home_tab.dart
git commit -m "feat(manager): replace three correction buttons with guided Ispravi stanje chooser"
```

---

## Self-Review notes

- **Spec coverage:** Chooser + sheet grouping → Task 3. Intent-first labels/descriptions → Global Constraints + Task 1/3. Single-option shortcut → Task 3 Step 3. Existing banner added to the two dialogs missing it → Task 2. Unchanged semantics/visibility → Task 3 reuses the existing booleans and handlers. Testing (§7) → Tasks 1–2 automated, Task 3 Step 7 manual.
- **Placeholder scan:** none — every step has concrete code/commands.
- **Type consistency:** `CorrectionOption` fields (`icon`/`color`/`title`/`description`/`onSelected`) are identical across Task 1 (definition/tests) and Task 3 (construction). Handler names match the verified source: `_onManagerStockCorrection`, `_onManagerSellableSaleCorrection`, `_onManagerStartSnapshotCorrection`. Dialog constructors match the verified signatures.
