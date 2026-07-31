import 'package:flutter/material.dart';

/// The "modal sheet" list surface: the scrolling body of the main tabs sits
/// on an elevated surface one step lighter than the scaffold — the same
/// visual language as the app's bottom-sheet dialogs — and the app bar
/// closes with the sheet's curved top edge.
class ModalSheetSurface {
  ModalSheetSurface._();

  /// Height of the curved cap strip at the bottom of the app bar.
  static const double capHeight = 28;

  /// Extra height the cap adds to a SliverAppBar's expandedHeight and
  /// FlexibleSpaceBar title padding so the image area stays the same.
  static const double capExtent = capHeight;

  /// The elevated sheet the list scrolls on.
  static Color background(BuildContext context) =>
      Theme.brightnessOf(context) == Brightness.dark
          ? const Color(0xff2a2a2a)
          : Colors.white;

  /// Card surface sitting on the sheet (one more step of elevation).
  static Color card(BuildContext context) =>
      Theme.brightnessOf(context) == Brightness.dark
          ? const Color(0xff323232)
          : const Color(0xfff6f4f2);

  /// Scoped theme for a whole tab: the scaffold becomes the elevated sheet
  /// and every `cardColor` consumer picks up the on-sheet card color.
  static Widget theme({required BuildContext context, required Widget child}) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        scaffoldBackgroundColor: background(context),
        cardColor: card(context),
      ),
      child: child,
    );
  }
}

/// SliverAppBar `bottom` that keeps the tab's pinned pills row and closes
/// the app bar with the curved top edge of the modal sheet.
class ModalSheetAppBarBottom extends StatelessWidget
    implements PreferredSizeWidget {
  const ModalSheetAppBarBottom({
    super.key,
    required this.child,
    this.childHeight = 56,
  });

  /// The pinned row (location toggle / filter pills) shown above the cap.
  final Widget child;
  final double childHeight;

  @override
  Size get preferredSize =>
      Size.fromHeight(childHeight + ModalSheetSurface.capHeight);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: childHeight, width: double.infinity, child: child),
        Container(
          height: ModalSheetSurface.capHeight,
          decoration: BoxDecoration(
            color: ModalSheetSurface.background(context),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(ModalSheetSurface.capHeight),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.10),
                blurRadius: 18,
                offset: const Offset(0, -8),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
