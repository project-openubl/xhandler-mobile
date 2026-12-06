import 'dart:async';

import 'package:go_router/go_router.dart' show NoTransitionPage;
import 'package:material_ui/material_ui.dart';

import '../window_size.dart';
import 'readable_width.dart';

/// Material's list-detail layout. On wide windows the item picked in a list
/// shows beside it, and what it opens (a form, another page) opens there
/// too; on narrower ones it opens as a page of its own. Wraps a page whose
/// body puts the list in [ListDetailPanes]; the page opens items with
/// [ListDetailState.open].
class ListDetail extends StatefulWidget {
  const ListDetail({super.key, required this.hint, required this.child});

  /// Beside the list until an item is picked, e.g. "Elige un cliente"
  final String hint;

  final Widget child;

  /// What [ListDetailState.open] selects for a new item, which no row is
  static const newItem = Object();

  /// Width of the list: Material's list-detail layout gives it a fixed
  /// width and the rest to the detail
  static const listWidth = 400.0;

  static ListDetailState of(BuildContext context) => maybeOf(context)!;

  static ListDetailState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Scope>()?.state;

  /// Whether the window has room for both: Material's "expanded" width or
  /// more, and not a phone in landscape, as wide but with room for a few
  /// rows only (under 480 dp is a compact height)
  static bool fits(BuildContext context) =>
      MediaQuery.sizeOf(context).height >= 480 &&
      switch (WindowSize.of(context)) {
        WindowSize.compact || WindowSize.medium => false,
        WindowSize.expanded || WindowSize.large => true,
      };

  @override
  State<ListDetail> createState() => ListDetailState();
}

class ListDetailState extends State<ListDetail> {
  final _navigator = GlobalKey<NavigatorState>();
  final _top = _TopRoute();

  /// The item picked and its page. Kept while the window narrows and
  /// widens again.
  Object? _selected;
  Widget? _page;

  /// Whether the list and the item picked show side by side
  bool get twoPanes => ListDetail.fits(context);

  /// The item shown beside the list, to highlight its row
  Object? get selected => twoPanes ? _selected : null;

  /// Opens [page] for the item [key] beside the list, or as a page of its
  /// own when there isn't room
  Future<void> open(BuildContext context, Object key, Widget page) async {
    if (!twoPanes) {
      await Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => page));
      return;
    }
    if (key == _selected) return;
    // A form with unsaved changes asks first; once it's closed, the row
    // picked again opens
    if (_top.route?.popDisposition == RoutePopDisposition.doNotPop) {
      unawaited(_navigator.currentState!.maybePop());
      return;
    }
    setState(() {
      _selected = key;
      _page = page;
    });
  }

  /// The detail popped itself, e.g. a form once saved
  void _removed(Page<Object?> page) {
    if (page.key == ValueKey(_selected)) {
      setState(() {
        _selected = null;
        _page = null;
      });
    }
  }

  Widget _pane() => Navigator(
    key: _navigator,
    observers: [_top],
    // Picking a row swaps the detail at once, as the list's highlight
    pages: [
      NoTransitionPage<void>(
        key: const ValueKey(ListDetail),
        child: Scaffold(body: Center(child: Text(widget.hint))),
      ),
      if (_page case final page?)
        NoTransitionPage<void>(
          key: ValueKey(_selected),
          child: ReadableWidth(child: page),
        ),
    ],
    onDidRemovePage: _removed,
  );

  @override
  Widget build(BuildContext context) => _Scope(
    state: this,
    twoPanes: twoPanes,
    selected: selected,
    child: widget.child,
  );
}

class _Scope extends InheritedWidget {
  const _Scope({
    required this.state,
    required this.twoPanes,
    required this.selected,
    required super.child,
  });

  final ListDetailState state;
  final bool twoPanes;
  final Object? selected;

  @override
  bool updateShouldNotify(_Scope old) =>
      twoPanes != old.twoPanes || selected != old.selected;
}

/// The list of a [ListDetail], with the item picked beside it when there's
/// room
class ListDetailPanes extends StatelessWidget {
  const ListDetailPanes({super.key, required this.list});

  final Widget list;

  @override
  Widget build(BuildContext context) {
    final detail = ListDetail.of(context);
    if (!detail.twoPanes) return list;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Each pane keeps the inset of its own edge (a notch, a navigation
        // bar) only
        MediaQuery.removePadding(
          context: context,
          removeRight: true,
          child: SizedBox(
            width: ListDetail.listWidth,
            // The row picked stands out from the rest; Material's default
            // only tints its text
            child: ListTileTheme.merge(
              selectedTileColor: Theme.of(context)
                  .colorScheme
                  .secondaryContainer,
              child: list,
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeLeft: true,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final media = MediaQuery.of(context);
                return MediaQuery(
                  // So the detail's breakpoints see the pane, not the window
                  data: media.copyWith(
                    size: Size(constraints.maxWidth, media.size.height),
                  ),
                  child: detail._pane(),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Tracks the pane's top route, to tell whether it may be closed
class _TopRoute extends NavigatorObserver {
  Route<Object?>? route;

  @override
  void didPush(Route<Object?> route, Route<Object?>? previousRoute) =>
      this.route = route;

  @override
  void didPop(Route<Object?> route, Route<Object?>? previousRoute) =>
      this.route = previousRoute;

  @override
  void didRemove(Route<Object?> route, Route<Object?>? previousRoute) {
    if (route == this.route) this.route = previousRoute;
  }

  @override
  void didReplace({Route<Object?>? newRoute, Route<Object?>? oldRoute}) {
    if (oldRoute == route) route = newRoute;
  }
}
