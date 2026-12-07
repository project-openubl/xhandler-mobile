import 'dart:async';

import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screen_brightness/screen_brightness.dart';

import '../../app_log.dart';
import '../../catalogs.dart';
import '../../data/database.dart';
import '../../router.dart';
import '../../strings.dart';
import '../../widgets/form_widgets.dart';
import '../lock/device_auth.dart';
import 'buyer_profile_form_page.dart';
import 'buyer_profile_repository.dart';

/// The user's own data as a customer, each shown to sellers as a QR
/// (docs/DESIGN.md §15.1). The home before any company ([home]), and a
/// page of the company's menu after.
class MyDataPage extends ConsumerWidget {
  const MyDataPage({super.key, this.home = false});

  /// The app's first page: its menu has the app's own pages, and a way to
  /// start issuing documents
  final bool home;

  void _edit(BuildContext context, [BuyerProfile? profile]) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BuyerProfileFormPage(profile: profile),
      ),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(buyerProfilesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(Strings.myData),
        actions: [if (home) const _HomeMenu()],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: Strings.newProfile,
        onPressed: () => _edit(context),
        child: const Icon(Icons.add),
      ),
      body: switch (profiles) {
        AsyncData(:final value) => ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            const ListTile(subtitle: Text(Strings.myDataHelp)),
            if (value.isEmpty)
              const ListTile(title: Text(Strings.noProfiles))
            else
              for (final profile in value)
                ListTile(
                  leading: const Icon(Icons.badge),
                  title: Text(profile.nombre),
                  subtitle: Text(
                    [
                      '${Catalogs.tiposDocumentoIdentidad[profile.tipoDocumentoIdentidad] ?? profile.tipoDocumentoIdentidad}'
                          ' ${profile.numeroDocumentoIdentidad}',
                      ?profile.email,
                    ].join('\n'),
                  ),
                  isThreeLine: profile.email != null,
                  onTap: () => _edit(context, profile),
                  trailing: IconButton.filledTonal(
                    tooltip: Strings.showQr,
                    icon: const Icon(Icons.qr_code_2),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CustomerQrPage(profile),
                      ),
                    ),
                  ),
                ),
          ],
        ),
        AsyncError() => ErrorRetry(
          onRetry: () => ref.invalidate(buyerProfilesProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// The home's menu before any company: issuing documents and the app's
/// own pages, which the company's menu has once there is one
class _HomeMenu extends StatelessWidget {
  const _HomeMenu();

  @override
  Widget build(BuildContext context) {
    final pages = [
      (Icons.business, Strings.issueDocuments, Routes.newCompany),
      (Icons.backup, Strings.backupTitle, Routes.backup),
      // Linux has no system unlock dialog for the app lock
      if (DeviceAuth.supported) (Icons.lock, Strings.security, Routes.security),
      (Icons.palette, Strings.appearance, Routes.appearance),
    ];
    return MenuAnchor(
      menuChildren: [
        for (final (icon, title, route) in pages)
          MenuItemButton(
            leadingIcon: Icon(icon),
            onPressed: () => unawaited(context.push(route)),
            child: Text(title),
          ),
      ],
      builder: (_, controller, _) => IconButton(
        tooltip: MaterialLocalizations.of(context).showMenuTooltip,
        icon: const Icon(Icons.more_vert),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

/// [profile]'s QR, big enough for the seller's camera. Dark on white in any
/// theme, as scanners expect, with the screen at full brightness while it
/// shows.
class CustomerQrPage extends StatefulWidget {
  const CustomerQrPage(this.profile, {super.key});

  final BuyerProfile profile;

  @override
  State<CustomerQrPage> createState() => _CustomerQrPageState();
}

class _CustomerQrPageState extends State<CustomerQrPage> {
  @override
  void initState() {
    super.initState();
    _brightness((screen) => screen.setApplicationScreenBrightness(1));
  }

  @override
  void dispose() {
    _brightness((screen) => screen.resetApplicationScreenBrightness());
    super.dispose();
  }

  /// Changes the app's brightness where the plugin exists (not on Linux or
  /// the web). A screen that can't change only makes the QR harder to scan.
  static void _brightness(Future<void> Function(ScreenBrightness) change) {
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.linux) return;
    unawaited(
      change(
        ScreenBrightness.instance,
      ).catchError((Object error) => AppLog.error('Screen brightness', error)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.myQr)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = (constraints.biggest.shortestSide - 48).clamp(
              120.0,
              400.0,
            );
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Semantics(
                    label: Strings.myQr,
                    image: true,
                    child: BarcodeWidget(
                      barcode: Barcode.qrCode(
                        errorCorrectLevel: BarcodeQRCorrectionLevel.medium,
                      ),
                      data: profile.qr.encode(),
                      width: side,
                      height: side,
                      color: Colors.black,
                      backgroundColor: Colors.white,
                      // The quiet zone scanners need around the code
                      padding: const EdgeInsets.all(16),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    profile.nombre,
                    style: text.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    '${Catalogs.tiposDocumentoIdentidad[profile.tipoDocumentoIdentidad] ?? profile.tipoDocumentoIdentidad}'
                    ' ${profile.numeroDocumentoIdentidad}',
                    style: text.bodyLarge,
                  ),
                  if (profile.email case final email?) Text(email),
                  const SizedBox(height: 16),
                  const Text(Strings.qrHelp, textAlign: TextAlign.center),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
