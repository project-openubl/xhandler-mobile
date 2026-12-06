import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../platform.dart';
import '../../window_size.dart';
import '../company/company_repository.dart';
import 'company_menu.dart';
import 'new_document.dart';

/// Around every page: on wide windows (Material's "large"), the company's
/// menu stays open beside them, as on a desktop app. On phones and narrower
/// windows the pages are on their own, and the home has the menu in a
/// drawer.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({
    super.key,
    required this.navigator,
    required this.location,
    required this.child,
  });

  /// The pages' navigator, which the menu's "Nuevo comprobante" opens forms
  /// in, beside the menu
  final GlobalKey<NavigatorState> navigator;

  /// The page shown
  final String location;

  final Widget child;

  /// Whether the menu is open beside the pages, so they need no drawer
  static bool hasSideMenu(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SideMenu>()?.shown ?? false;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final _newDocumentMenu = MenuController();

  void _open(Widget page) => widget.navigator.currentState!.push(
    MaterialPageRoute<void>(builder: (_) => page),
  );

  @override
  Widget build(BuildContext context) {
    final company = ref.watch(activeCompanyProvider).value;
    final sideMenu =
        company != null && WindowSize.of(context) == WindowSize.large;
    return CallbackShortcuts(
      bindings: {
        if (sideMenu)
          shortcut(LogicalKeyboardKey.keyN): () =>
              NewDocumentButton.toggle(_newDocumentMenu),
      },
      // For the shortcut on pages that take no focus themselves
      child: Focus(
        autofocus: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (sideMenu)
              CompanyMenu.permanent(
                activeId: company.id,
                location: widget.location,
                header: NewDocumentButton(
                  company,
                  open: _open,
                  menu: _newDocumentMenu,
                ),
              ),
            // The same widgets at any width, so the pages keep their state
            // when the window crosses it
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final media = MediaQuery.of(context);
                  return MediaQuery(
                    // So the pages' breakpoints see the room left
                    data: sideMenu
                        ? media.copyWith(
                            size: Size(constraints.maxWidth, media.size.height),
                            padding: media.padding.copyWith(left: 0),
                            viewPadding: media.viewPadding.copyWith(left: 0),
                          )
                        : media,
                    child: _SideMenu(shown: sideMenu, child: widget.child),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SideMenu extends InheritedWidget {
  const _SideMenu({required this.shown, required super.child});

  final bool shown;

  @override
  bool updateShouldNotify(_SideMenu old) => shown != old.shown;
}
