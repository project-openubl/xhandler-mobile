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
import '../../widgets/list_detail.dart';
import '../../widgets/readable_width.dart';
import '../../widgets/test_mode_banner.dart';
import '../backup/backup_page.dart';
import '../company/certificate_status.dart';
import '../company/company_repository.dart';
import '../document/document_detail_page.dart';
import '../document/documents_list.dart';
import '../purchases/buyer_profile_form_page.dart';
import '../purchases/buyer_profile_repository.dart';
import '../purchases/my_data_page.dart';
import 'app_shell.dart';
import 'company_menu.dart';
import 'new_document.dart';
import 'setup_checklist.dart';

/// The active company's home, or a welcome page before the first company
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(activeCompanyProvider)) {
      // The first page, which isn't kept at a readable width for it: the
      // company's home lays itself out for wide windows
      AsyncData(value: final company?) => ListDetail(
        // Another company or environment has other documents
        key: ValueKey((company.id, company.sunatEnvironment)),
        hint: Strings.selectDocument,
        child: _CompanyHome(company),
      ),
      // Before any company: the user's data as a customer, once there is
      // some, or the welcome page that offers both sides of a sale
      AsyncData() => const ReadableWidth(child: _CustomerHome()),
      AsyncError() => Scaffold(
        body: ErrorRetry(onRetry: () => ref.invalidate(activeCompanyProvider)),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

/// "Mis datos" once the user has some, or else the welcome page
class _CustomerHome extends ConsumerWidget {
  const _CustomerHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(buyerProfilesProvider)) {
      AsyncData(value: []) => const _WelcomePage(),
      AsyncData() => const MyDataPage(home: true),
      AsyncError() => Scaffold(
        body: ErrorRetry(onRetry: () => ref.invalidate(buyerProfilesProvider)),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

/// The first launch: keep one's purchases (the customer's side), issue
/// documents (the seller's) or restore a backup
class _WelcomePage extends StatelessWidget {
  const _WelcomePage();

  void _keepPurchases(BuildContext context) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const BuyerProfileFormPage()),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  Strings.welcomeTitle,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 16),
                const Text(Strings.welcomeText),
                const SizedBox(height: 24),
                _Choice(
                  icon: Icons.qr_code_2,
                  title: Strings.keepPurchases,
                  help: Strings.keepPurchasesHelp,
                  onTap: () => _keepPurchases(context),
                ),
                const SizedBox(height: 12),
                _Choice(
                  icon: Icons.business,
                  title: Strings.issueDocuments,
                  help: Strings.issueDocumentsHelp,
                  onTap: () => context.push(Routes.newCompany),
                ),
                const SizedBox(height: 24),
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
      ),
    );
  }
}

/// One of the welcome page's options
class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.help,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String help;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(help),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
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
  final _search = FocusNode();

  Company get company => widget.company;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  /// On wide windows, a menu under the button rather than a sheet
  final _newDocumentMenu = MenuController();

  @override
  Widget build(BuildContext context) {
    final detail = ListDetail.of(context);
    final twoPanes = detail.twoPanes;
    // The menu, with "Nuevo comprobante", open beside every page instead
    final sideMenu = AppShell.hasSideMenu(context);
    // Keyed so the filters reset when switching company
    final documents = DocumentsList(
      company,
      key: ValueKey(company.id),
      selectedId: detail.selected as String?,
      onOpen: (id) => detail.open(
        context,
        id,
        // Keyed so another document starts at the top
        DocumentDetailPage(documentId: id, key: ValueKey(id)),
      ),
      searchFocus: _search,
    );
    // Shortcuts work while the focus is on this page, which takes it
    return CallbackShortcuts(
      bindings: {
        // The side menu's own, beside every page
        if (!sideMenu)
          shortcut(LogicalKeyboardKey.keyN): twoPanes
              ? () => NewDocumentButton.toggle(_newDocumentMenu)
              : () => showNewDocumentSheet(context, company, _open),
        shortcut(LogicalKeyboardKey.keyF): _search.requestFocus,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Text(company.nombreComercial ?? company.razonSocial),
          ),
          drawer: sideMenu ? null : CompanyMenu(activeId: company.id),
          // Over the list, not the document next to it
          floatingActionButtonLocation: twoPanes
              ? FloatingActionButtonLocation.startFloat
              : null,
          floatingActionButton: sideMenu
              ? null
              : NewDocumentButton(
                  company,
                  open: _open,
                  menu: twoPanes ? _newDocumentMenu : null,
                ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (company.sunatEnvironment == SunatEnvironment.beta) ...[
                const TestModeBanner(),
                SetupChecklist(company),
              ],
              CertificateWarningBanner(company.id),
              Expanded(child: ListDetailPanes(list: documents)),
            ],
          ),
        ),
      ),
    );
  }
}
