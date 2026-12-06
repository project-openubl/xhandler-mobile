import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../router.dart';

/// Keeps a page at a readable width on tablets and wide windows, so forms
/// and lists don't stretch across the screen. Above Material's "expanded"
/// width (840 dp) the page is centred at that width.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.child});

  static const maxWidth = 840.0;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width <= maxWidth) return child;
    // The column is this far from each side of the screen: side insets
    // (cut-outs, a navigation bar in landscape) within it don't reach it
    final gap = (media.size.width - maxWidth) / 2;
    EdgeInsets inside(EdgeInsets insets) => insets.copyWith(
      left: max(0, insets.left - gap),
      right: max(0, insets.right - gap),
    );
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: Center(
        child: MediaQuery(
          // So layout that reads MediaQuery (breakpoints, dialogs) sees the
          // column, not the screen
          data: media.copyWith(
            size: Size(maxWidth, media.size.height),
            padding: inside(media.padding),
            viewPadding: inside(media.viewPadding),
            systemGestureInsets: inside(media.systemGestureInsets),
            // A foldable's hinge is in screen coordinates
            displayFeatures: const [],
          ),
          child: SizedBox(width: maxWidth, child: child),
        ),
      ),
    );
  }
}

/// The platform's page transitions, with every page at a [ReadableWidth]
/// but those with a list and its detail (the item picked beside the list,
/// at a readable width itself). Pages pushed by the router and by
/// `Navigator.push` all go through here.
class ReadablePageTransitions extends PageTransitionsTheme {
  const ReadablePageTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => super.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    // By name: the first page isn't always the home, e.g. after creating
    // the first company the router goes straight to its settings
    _listDetail.contains(route.settings.name)
        ? child
        : ReadableWidth(child: child),
  );

  static const _listDetail = {
    Routes.home,
    Routes.customers,
    Routes.products,
    Routes.companySettings,
  };
}
