import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../router.dart';
import '../../strings.dart';
import '../company/company_repository.dart';
import '../lock/device_auth.dart';

/// Switches between companies and opens the company's pages: the home's
/// drawer on phones, or a side menu that stays open beside every page on
/// wide windows ([CompanyMenu.permanent])
class CompanyMenu extends ConsumerWidget {
  const CompanyMenu({super.key, required this.activeId})
    : location = null,
      header = null;

  const CompanyMenu.permanent({
    super.key,
    required this.activeId,
    required String this.location,
    required Widget this.header,
  });

  final String activeId;

  /// The page shown, whose item is highlighted. Null in the drawer.
  final String? location;

  /// Above the companies: "Nuevo comprobante" in the side menu
  final Widget? header;

  bool get _permanent => location != null;

  /// The item of [location]: its own, or the one of the page it's under
  /// (e.g. "Empresa" for its certificate)
  String? _selected(List<String> routes) {
    final location = this.location;
    if (location == null) return null;
    if (location == Routes.home) return Routes.home;
    String? selected;
    for (final route in routes) {
      if (route == Routes.home) continue;
      if ((location == route || location.startsWith('$route/')) &&
          route.length > (selected?.length ?? 0)) {
        selected = route;
      }
    }
    return selected;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final companies = ref.watch(companiesProvider).value ?? const [];
    final pages = [
      // Back to the list from any page; the drawer only opens on the list
      if (_permanent) (Icons.receipt_long, Strings.documents, Routes.home),
      (Icons.people, Strings.customers, Routes.customers),
      (Icons.inventory_2, Strings.products, Routes.products),
      (Icons.numbers, Strings.series, Routes.series),
      (Icons.settings, Strings.companySettings, Routes.companySettings),
      (Icons.bar_chart, Strings.reports, Routes.reports),
      // The user's own data as a customer, not the company's
      (Icons.qr_code_2, Strings.myData, Routes.myData),
      (Icons.backup, Strings.backupTitle, Routes.backup),
      // Linux has no system unlock dialog for the app lock
      if (DeviceAuth.supported) (Icons.lock, Strings.security, Routes.security),
      (Icons.palette, Strings.appearance, Routes.appearance),
    ];
    final selected = _selected([for (final (_, _, route) in pages) route]);

    void open(String route) {
      // Before the drawer closes, taking this context with it
      final router = GoRouter.of(context);
      if (_permanent) {
        // In place of the page shown, over the home
        router.go(route);
      } else {
        Scaffold.of(context).closeDrawer();
        unawaited(router.push(route));
      }
    }

    final menu = NavigationDrawer(
      children: [
        if (header case final header?)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Align(alignment: Alignment.centerLeft, child: header),
          ),
        for (final company in companies)
          ListTile(
            leading: const Icon(Icons.business),
            title: Text(company.razonSocial),
            subtitle: Text(company.ruc),
            selected: company.id == activeId,
            onTap: () async {
              if (!_permanent) Scaffold.of(context).closeDrawer();
              await ref.read(companyRepositoryProvider).setActive(company.id);
            },
          ),
        ListTile(
          leading: const Icon(Icons.add),
          title: const Text(Strings.addCompany),
          onTap: () => open(Routes.newCompany),
        ),
        const Divider(),
        for (final (icon, title, route) in pages)
          ListTile(
            leading: Icon(icon),
            title: Text(title),
            selected: route == selected,
            onTap: () => open(route),
          ),
      ],
    );
    // Material's standard drawer, beside the page, is square; the rounded
    // corners are the modal one's, over the page
    return _permanent
        ? DrawerTheme(
            data: const DrawerThemeData(shape: RoundedRectangleBorder()),
            child: menu,
          )
        : menu;
  }
}
