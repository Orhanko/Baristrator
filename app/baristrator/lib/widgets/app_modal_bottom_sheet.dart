import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Optional extra space below the system top inset on every app bottom sheet.
const double kAppModalBottomSheetExtraTopPadding = 12;

/// Extra breathing room above the home indicator inside every app bottom sheet.
const double kAppModalBottomSheetExtraBottomPadding = 24;

/// Default max height as a fraction of the screen (Flutter route constraint).
const double kAppModalBottomSheetMaxHeightFraction = 0.9;

void _dismissBottomSheetKeyboard() {
  FocusManager.instance.primaryFocus?.unfocus();
}

/// Scrollable body for short form bottom sheets.
///
/// Keyboard lift is handled by [showAppModalBottomSheet] — do not add extra
/// [MediaQuery.viewInsets] padding around this widget.
class AppModalScrollBody extends StatelessWidget {
  const AppModalScrollBody({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.useSafeArea = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool useSafeArea;

  @override
  Widget build(BuildContext context) {
    final body = SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Padding(padding: padding, child: child),
    );
    if (useSafeArea) {
      return SafeArea(child: body);
    }
    return body;
  }
}

/// Opens a bottom sheet using Flutter's native modal route behavior.
///
/// - [useSafeArea] on the route keeps content below the status bar / island
/// - [constraints] caps how tall the sheet can grow
/// - bottom [viewInsets] padding lifts the sheet above the keyboard
/// - tapping empty sheet area dismisses the keyboard
Future<T?> showAppModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  ShapeBorder? shape,
  bool isScrollControlled = true,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useRootNavigator = false,
  RouteSettings? routeSettings,
  BoxConstraints? constraints,
  double extraTopPadding = kAppModalBottomSheetExtraTopPadding,
  double extraBottomPadding = kAppModalBottomSheetExtraBottomPadding,
  double maxHeightFraction = kAppModalBottomSheetMaxHeightFraction,
  bool useRouteSafeArea = true,
}) {
  assert(extraTopPadding >= 0, 'extraTopPadding must be >= 0');
  assert(extraBottomPadding >= 0, 'extraBottomPadding must be >= 0');
  assert(
    maxHeightFraction > 0 && maxHeightFraction <= 1,
    'maxHeightFraction must be between 0 and 1',
  );

  final theme = Theme.of(context);
  final sheetColor = backgroundColor ??
      theme.bottomSheetTheme.backgroundColor ??
      theme.cardColor;
  final sheetShape = shape ??
      const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      );

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useRouteSafeArea,
    backgroundColor: sheetColor,
    shape: sheetShape,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useRootNavigator: useRootNavigator,
    routeSettings: routeSettings,
    constraints: constraints ??
        BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * maxHeightFraction,
        ),
    builder: (sheetContext) {
      final mediaQuery = MediaQuery.of(sheetContext);
      final viewInsets = mediaQuery.viewInsets;
      final maxContentHeight = math.min(
        mediaQuery.size.height * maxHeightFraction,
        mediaQuery.size.height -
            viewInsets.bottom -
            extraTopPadding -
            extraBottomPadding,
      );

      return AnimatedPadding(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(
          top: extraTopPadding,
          bottom: viewInsets.bottom + extraBottomPadding,
        ),
        child: MediaQuery(
          data: mediaQuery.removeViewInsets(removeBottom: true),
          child: GestureDetector(
            onTap: _dismissBottomSheetKeyboard,
            behavior: HitTestBehavior.opaque,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxContentHeight),
              child: Builder(
                builder: (innerContext) => builder(innerContext),
              ),
            ),
          ),
        ),
      );
    },
  );
}
