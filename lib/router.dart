import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/database.dart';
import 'features/appearance/appearance_page.dart';
import 'features/backup/backup_page.dart';
import 'features/company/active_company_page.dart';
import 'features/company/certificate_page.dart';
import 'features/company/company_form_page.dart';
import 'features/company/company_settings_page.dart';
import 'features/company/credentials_page.dart';
import 'features/customer/customers_page.dart';
import 'features/customer/lookup_settings_page.dart';
import 'features/delivery/email_settings_page.dart';
import 'features/diagnostics/diagnostics_page.dart';
import 'features/document/document_detail_page.dart';
import 'features/home/app_shell.dart';
import 'features/home/home_page.dart';
import 'features/lock/security_page.dart';
import 'features/product/products_page.dart';
import 'features/purchases/my_data_page.dart';
import 'features/reports/reports_page.dart';
import 'features/series/series_page.dart';
import 'widgets/readable_width.dart';

/// Routes of the app. Pages under `/company` work on the active company.
abstract final class Routes {
  static const home = '/';
  static const newCompany = '/new-company';
  static const companySettings = '/company';
  static const editCompany = '/company/edit';
  static const certificate = '/company/certificate';
  static const credentials = '/company/credentials';
  static const series = '/company/series';
  static const diagnostics = '/company/diagnostics';
  static const lookupSettings = '/company/lookup';
  static const customers = '/company/customers';
  static const products = '/company/products';
  static const emailSettings = '/company/email';
  static const backup = '/backup';
  static const security = '/security';
  static const appearance = '/appearance';
  static const myData = '/my-data';
  static const documentPattern = '/documents/:id';
  static String document(String id) => '/documents/$id';
  static const reports = '/company/reports';
}

/// Under the home, so going to a page leaves the home beneath it to go
/// back to: the paths are relative to it. Named by its whole path, which
/// its page takes as name (see [ReadablePageTransitions]).
GoRoute _route(String path, Widget Function(GoRouterState) page) => GoRoute(
  path: path.substring(1),
  name: path,
  builder: (_, state) => page(state),
);

GoRoute _companyRoute(String path, Widget Function(Company) page) =>
    _route(path, (_) => ActiveCompanyPage(builder: page));

GoRouter buildRouter() {
  final pages = GlobalKey<NavigatorState>();
  return GoRouter(
    routes: [
      ShellRoute(
        navigatorKey: pages,
        // Not a page of its own to open, nor kept at a readable width as
        // the theme's page transitions keep pages: it's the whole window
        pageBuilder: (_, state, child) => NoTransitionPage(
          child: AppShell(
            navigator: pages,
            location: state.uri.path,
            child: child,
          ),
        ),
        routes: [
          GoRoute(
            path: Routes.home,
            builder: (_, _) => const HomePage(),
            routes: [
              _route(Routes.newCompany, (_) => const CompanyFormPage()),
              _companyRoute(Routes.companySettings, CompanySettingsPage.new),
              _companyRoute(
                Routes.editCompany,
                (company) => CompanyFormPage(company: company),
              ),
              _companyRoute(Routes.certificate, CertificatePage.new),
              _companyRoute(Routes.credentials, CredentialsPage.new),
              _companyRoute(Routes.series, SeriesPage.new),
              _companyRoute(Routes.lookupSettings, LookupSettingsPage.new),
              _companyRoute(Routes.customers, CustomersPage.new),
              _companyRoute(Routes.products, ProductsPage.new),
              _companyRoute(Routes.emailSettings, EmailSettingsPage.new),
              _companyRoute(Routes.reports, ReportsPage.new),
              _route(Routes.backup, (_) => const BackupPage()),
              _route(Routes.security, (_) => const SecurityPage()),
              _route(Routes.appearance, (_) => const AppearancePage()),
              _route(Routes.myData, (_) => const MyDataPage()),
              _route(
                Routes.documentPattern,
                (state) =>
                    DocumentDetailPage(documentId: state.pathParameters['id']!),
              ),
              _route(Routes.diagnostics, (_) => const DiagnosticsPage()),
            ],
          ),
        ],
      ),
    ],
  );
}
