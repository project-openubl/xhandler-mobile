import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../router.dart';
import '../../src/rust/api/sunat.dart';
import '../../strings.dart';
import '../../widgets/form_widgets.dart';
import '../../widgets/list_detail.dart';
import '../customer/lookup_settings_page.dart';
import '../delivery/email_settings_page.dart';
import '../diagnostics/diagnostics_page.dart';
import '../series/series_page.dart';
import '../series/series_repository.dart';
import 'certificate_page.dart';
import 'company_form_page.dart';
import 'company_repository.dart';
import 'credentials_page.dart';

/// Settings of the active company
class CompanySettingsPage extends StatelessWidget {
  const CompanySettingsPage(this.company, {super.key});

  final Company company;

  @override
  Widget build(BuildContext context) => ListDetail(
    hint: Strings.chooseSetting,
    // Below the ListDetail, to open sections in it
    child: Consumer(
      builder: (context, ref, _) {
        final testMode = company.sunatEnvironment == SunatEnvironment.beta;
        final error = Theme.of(context).colorScheme.error;
        final detail = ListDetail.of(context);
        // Beside the list on wide windows, else at its own address
        ListTile section(
          IconData icon,
          String title,
          String route,
          Widget page, {
          String? subtitle,
        }) => ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          selected: detail.selected == route,
          onTap: () => detail.twoPanes
              ? detail.open(context, route, page)
              : context.push(route),
        );

        return Scaffold(
          appBar: AppBar(title: Text(company.razonSocial)),
          body: ListDetailPanes(
            list: ListView(
              children: [
                section(
                  Icons.business,
                  Strings.companyData,
                  Routes.editCompany,
                  CompanyFormPage(company: company),
                  subtitle: company.ruc,
                ),
                section(
                  Icons.verified_user,
                  Strings.certificate,
                  Routes.certificate,
                  CertificatePage(company),
                ),
                section(
                  Icons.key,
                  Strings.credentials,
                  Routes.credentials,
                  CredentialsPage(company),
                ),
                section(
                  Icons.email,
                  Strings.emailSettings,
                  Routes.emailSettings,
                  EmailSettingsPage(company),
                ),
                section(
                  Icons.numbers,
                  Strings.series,
                  Routes.series,
                  SeriesPage(company),
                ),
                section(
                  Icons.travel_explore,
                  Strings.lookupSettings,
                  Routes.lookupSettings,
                  LookupSettingsPage(company),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.science),
                  title: const Text(Strings.testModeSwitch),
                  subtitle: const Text(Strings.testModeHelp),
                  value: testMode,
                  onChanged: (beta) => _setTestMode(context, ref, beta),
                ),
                section(
                  Icons.health_and_safety,
                  Strings.diagnostics,
                  Routes.diagnostics,
                  const DiagnosticsPage(),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.delete, color: error),
                  title: Text(
                    Strings.deleteCompany,
                    style: TextStyle(color: error),
                  ),
                  onTap: () => _delete(context, ref),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  /// Leaving test mode needs the certificate and SOL credentials, and the
  /// user's confirmation: documents become real.
  Future<void> _setTestMode(
    BuildContext context,
    WidgetRef ref,
    bool beta,
  ) async {
    final repository = ref.read(companyRepositoryProvider);
    final series = ref.read(seriesRepositoryProvider);
    if (!beta) {
      final secrets = await repository.readSecrets(company.id);
      if (!context.mounted) return;
      if (secrets.certificate == null ||
          secrets.solUsername == null ||
          secrets.solPassword == null) {
        showMessage(context, Strings.productionMissing);
        return;
      }
      if (!await confirm(
        context,
        message: Strings.productionConfirm,
        accept: Strings.productionAccept,
      )) {
        return;
      }
    }
    final environment = beta
        ? SunatEnvironment.beta
        : SunatEnvironment.production;
    await repository.update(
      company.id,
      CompaniesCompanion(sunatEnvironment: Value(environment)),
    );
    // Test documents don't use up real numbers
    await series.resetNumbers(company.id, environment);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(companyRepositoryProvider);
    if (!await confirm(
      context,
      title: company.razonSocial,
      message: Strings.deleteCompanyConfirm,
      accept: Strings.delete,
    )) {
      return;
    }
    await repository.delete(company.id);
    if (context.mounted) context.go(Routes.home);
  }
}
