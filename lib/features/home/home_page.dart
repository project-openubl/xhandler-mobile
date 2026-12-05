import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../platform.dart';
import '../../router.dart';
import '../../src/rust/api/sunat.dart';
import '../../strings.dart';
import '../../widgets/form_widgets.dart';
import '../../widgets/readable_width.dart';
import '../../widgets/test_mode_banner.dart';
import '../../window_size.dart';
import '../backup/backup_page.dart';
import '../company/certificate_status.dart';
import '../company/company_repository.dart';
import '../despatch/despatch_advice_form_page.dart';
import '../document/document_detail_page.dart';
import '../document/documents_list.dart';
import '../document/invoice_form_page.dart';
import '../document/perception_retention_form_page.dart';
import '../document/quick_sale_page.dart';
import '../lock/device_auth.dart';
import 'setup_checklist.dart';

/// The active company's home, or a welcome page before the first company
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(activeCompanyProvider)) {
      // The first page, which isn't kept at a readable width for it: the
      // company's home lays itself out for wide windows
      AsyncData(value: final company?) => _CompanyHome(company),
      AsyncData() => const ReadableWidth(child: _WelcomePage()),
      AsyncError() => Scaffold(
        body: ErrorRetry(onRetry: () => ref.invalidate(activeCompanyProvider)),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                Strings.welcomeTitle,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 16),
              const Text(Strings.welcomeText),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: () => context.push(Routes.newCompany),
                child: const Text(Strings.createCompany),
              ),
              const SizedBox(height: 12),
              Consumer(
                builder: (context, ref, _) => OutlinedButton(
                  onPressed: () => restoreBackup(context, ref),
                  child: const Text(Strings.restoreBackup),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The company's documents; on wide windows (Material's "expanded"), the
/// one picked shows next to the list instead of on its own page
class _CompanyHome extends StatefulWidget {
  const _CompanyHome(this.company);

  final Company company;

  @override
  State<_CompanyHome> createState() => _CompanyHomeState();
}

class _CompanyHomeState extends State<_CompanyHome> {
  /// The document shown next to the list. Kept while the window narrows
  /// and widens again; another company or environment has other documents.
  String? _selectedId;

  final _search = FocusNode();

  Company get company => widget.company;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(_CompanyHome old) {
    super.didUpdateWidget(old);
    if (old.company.id != company.id ||
        old.company.sunatEnvironment != company.sunatEnvironment) {
      _selectedId = null;
    }
  }

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  /// The documents "Nuevo comprobante" offers
  List<({IconData icon, String title, String help, Widget page})>
  get _newDocuments => [
    (
      icon: Icons.point_of_sale,
      title: Strings.quickSale,
      help: Strings.quickSaleHelp,
      page: QuickSalePage(company),
    ),
    for (final (tipo, icon, title, help) in const [
      ('03', Icons.receipt_long, Strings.boleta, Strings.boletaHelp),
      ('01', Icons.request_quote, Strings.factura, Strings.facturaHelp),
    ])
      (
        icon: icon,
        title: title,
        help: help,
        page: InvoiceFormPage(company, tipoComprobante: tipo),
      ),
    (
      icon: Icons.local_shipping,
      title: Strings.guia,
      help: Strings.guiaHelp,
      page: DespatchAdviceFormPage(company),
    ),
    for (final (tipo, title, help) in [
      if (company.esAgentePercepcion)
        ('40', Strings.percepcion, Strings.percepcionHelp),
      if (company.esAgenteRetencion)
        ('20', Strings.retencion, Strings.retencionHelp),
    ])
      (
        icon: Icons.percent,
        title: title,
        help: help,
        page: PerceptionRetentionFormPage(company, tipoComprobante: tipo),
      ),
  ];

  /// Asks which document to make, and opens its form
  Future<void> _chooseNewDocument() => showModalBottomSheet<void>(
    context: context,
    // Six options with percepción and retención: let the sheet grow
    // past the default 9/16 height cap and scroll when it doesn't fit
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final document in _newDocuments)
              ListTile(
                leading: Icon(document.icon),
                title: Text(document.title),
                subtitle: Text(document.help),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _open(document.page);
                },
              ),
          ],
        ),
      ),
    ),
  );

  /// On wide windows, a menu under the button rather than a sheet
  final _newDocumentMenu = MenuController();

  void _toggleNewDocumentMenu() => _newDocumentMenu.isOpen
      ? _newDocumentMenu.close()
      : _newDocumentMenu.open();

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.of(context);
    // A phone in landscape is as wide, but the banners would leave the list
    // a few rows: Material calls under 480 dp a compact height
    final twoPanes =
        MediaQuery.sizeOf(context).height >= 480 &&
        switch (size) {
          WindowSize.compact || WindowSize.medium => false,
          WindowSize.expanded || WindowSize.large => true,
        };
    // Wide enough for the menu to stay open beside the list and document
    final sideMenu = size == WindowSize.large;
    final chooseNewDocument = twoPanes
        ? _toggleNewDocumentMenu
        : _chooseNewDocument;
    Widget newDocument = FloatingActionButton.extended(
      onPressed: chooseNewDocument,
      // Hovering tells a keyboard's shortcut
      tooltip: isDesktop
          ? '${Strings.newDocument} '
                '(${shortcutLabel(LogicalKeyboardKey.keyN)})'
          : null,
      icon: const Icon(Icons.add),
      label: const Text(Strings.newDocument),
    );
    if (twoPanes) {
      newDocument = MenuAnchor(
        controller: _newDocumentMenu,
        menuChildren: [
          for (final (index, document) in _newDocuments.indexed)
            MenuItemButton(
              // So arrow keys work right after Ctrl+N
              autofocus: index == 0,
              leadingIcon: Icon(document.icon),
              onPressed: () => _open(document.page),
              child: Text(document.title),
            ),
        ],
        child: newDocument,
      );
    }
    // Keyed so the filters reset when switching company
    final documents = DocumentsList(
      company,
      key: ValueKey(company.id),
      selectedId: twoPanes ? _selectedId : null,
      onOpen: twoPanes ? (id) => setState(() => _selectedId = id) : null,
      searchFocus: _search,
    );
    // Shortcuts work while the focus is on this page, which takes it
    return CallbackShortcuts(
      bindings: {
        shortcut(LogicalKeyboardKey.keyN): chooseNewDocument,
        shortcut(LogicalKeyboardKey.keyF): _search.requestFocus,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Text(company.nombreComercial ?? company.razonSocial),
          ),
          drawer: sideMenu ? null : _CompanyDrawer(activeId: company.id),
          // Over the list, not the document next to it
          floatingActionButtonLocation: twoPanes
              ? FloatingActionButtonLocation.startFloat
              : null,
          // With the side menu, at its top
          floatingActionButton: sideMenu ? null : newDocument,
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (sideMenu)
                _CompanyDrawer(activeId: company.id, header: newDocument),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (company.sunatEnvironment == SunatEnvironment.beta) ...[
                      const TestModeBanner(),
                      SetupChecklist(company),
                    ],
                    CertificateWarningBanner(company.id),
                    Expanded(
                      child: twoPanes
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Each pane keeps the inset of its own edge
                                // (a notch, a navigation bar) only
                                MediaQuery.removePadding(
                                  context: context,
                                  removeLeft: sideMenu,
                                  removeRight: true,
                                  child: SizedBox(
                                    width: _listWidth,
                                    child: documents,
                                  ),
                                ),
                                const VerticalDivider(width: 1),
                                Expanded(
                                  child: MediaQuery.removePadding(
                                    context: context,
                                    removeLeft: true,
                                    child: _DocumentPane(_selectedId),
                                  ),
                                ),
                              ],
                            )
                          : documents,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Width of the list next to a document: Material's list-detail layout
/// gives the list a fixed width and the rest to the detail
const _listWidth = 400.0;

/// The document picked in the list, at a readable width, or a hint to pick
/// one
class _DocumentPane extends StatelessWidget {
  const _DocumentPane(this.documentId);

  final String? documentId;

  @override
  Widget build(BuildContext context) => switch (documentId) {
    null => const Center(child: Text(Strings.selectDocument)),
    final id => Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: ReadableWidth.maxWidth),
        // Keyed so another document starts at the top
        child: DocumentDetailPage(documentId: id, key: ValueKey(id)),
      ),
    ),
  };
}

/// Switches between companies and opens the company's pages: a drawer, or
/// a side menu that stays open on wide windows
class _CompanyDrawer extends ConsumerWidget {
  const _CompanyDrawer({required this.activeId, this.header});

  final String activeId;

  /// Above the companies, e.g. "Nuevo comprobante" in the side menu
  final Widget? header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final companies = ref.watch(companiesProvider).value ?? const [];
    void open(String route) {
      // Before the drawer closes, taking this context with it
      final router = GoRouter.of(context);
      Scaffold.of(context).closeDrawer();
      unawaited(router.push(route));
    }

    return NavigationDrawer(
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
              Scaffold.of(context).closeDrawer();
              await ref.read(companyRepositoryProvider).setActive(company.id);
            },
          ),
        ListTile(
          leading: const Icon(Icons.add),
          title: const Text(Strings.addCompany),
          onTap: () => open(Routes.newCompany),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.people),
          title: const Text(Strings.customers),
          onTap: () => open(Routes.customers),
        ),
        ListTile(
          leading: const Icon(Icons.inventory_2),
          title: const Text(Strings.products),
          onTap: () => open(Routes.products),
        ),
        ListTile(
          leading: const Icon(Icons.numbers),
          title: const Text(Strings.series),
          onTap: () => open(Routes.series),
        ),
        ListTile(
          leading: const Icon(Icons.settings),
          title: const Text(Strings.companySettings),
          onTap: () => open(Routes.companySettings),
        ),
        ListTile(
          leading: const Icon(Icons.bar_chart),
          title: const Text(Strings.reports),
          onTap: () => open(Routes.reports),
        ),
        ListTile(
          leading: const Icon(Icons.backup),
          title: const Text(Strings.backupTitle),
          onTap: () => open(Routes.backup),
        ),
        // Linux has no system unlock dialog for the app lock
        if (DeviceAuth.supported)
          ListTile(
            leading: const Icon(Icons.lock),
            title: const Text(Strings.security),
            onTap: () => open(Routes.security),
          ),
        ListTile(
          leading: const Icon(Icons.palette),
          title: const Text(Strings.appearance),
          onTap: () => open(Routes.appearance),
        ),
      ],
    );
  }
}
