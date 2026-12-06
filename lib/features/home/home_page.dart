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
import '../document/document_detail_page.dart';
import '../document/documents_list.dart';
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

  /// On wide windows, a menu under the button rather than a sheet
  final _newDocumentMenu = MenuController();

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
    // The menu, with "Nuevo comprobante", open beside every page instead
    final sideMenu = AppShell.hasSideMenu(context);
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
              Expanded(
                child: twoPanes
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Each pane keeps the inset of its own edge
                          // (a notch, a navigation bar) only
                          MediaQuery.removePadding(
                            context: context,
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
