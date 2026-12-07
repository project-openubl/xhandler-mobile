import 'dart:convert';

import 'package:barcode_widget/barcode_widget.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xhandler_mobile/data/database.dart';
import 'package:xhandler_mobile/data/providers.dart';
import 'package:xhandler_mobile/features/backup/backup_page.dart';
import 'package:xhandler_mobile/features/backup/backup_service.dart';
import 'package:xhandler_mobile/features/document/document_detail_page.dart';
import 'package:xhandler_mobile/features/document/invoice_form_page.dart';
import 'package:xhandler_mobile/features/home/home_page.dart';
import 'package:xhandler_mobile/features/purchases/buyer_profile_form_page.dart';
import 'package:xhandler_mobile/features/reports/reports_page.dart';
import 'package:xhandler_mobile/router.dart';
import 'package:xhandler_mobile/strings.dart';
import 'package:xhandler_mobile/widgets/readable_width.dart';

import '../helpers.dart';

void main() {
  group('HomePage', () {
    testWidgets('welcomes a new user', (tester) async {
      final data = TestData();
      await data.pump(tester, const HomePage(), settle: false);
      await data.waitFor(tester, find.text(Strings.welcomeTitle));

      // Either side of a sale, or a backup
      expect(find.text(Strings.keepPurchases), findsOneWidget);
      expect(find.text(Strings.issueDocuments), findsOneWidget);
      expect(find.text(Strings.restoreBackup), findsOneWidget);
      await data.unmount(tester);
    });

    testWidgets('a new customer saves their data and gets Mis datos as home', (
      tester,
    ) async {
      final data = TestData();
      await data.pump(tester, const HomePage(), settle: false);
      await data.waitFor(tester, find.text(Strings.keepPurchases));
      await tester.tap(find.text(Strings.keepPurchases));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, '${Strings.numeroDocumento} *'),
        '12345678',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '${Strings.nombre} *'),
        'Juan Pérez',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, Strings.email),
        'juan@correo.pe',
      );
      await data.tapAndWait(tester);
      await data.waitFor(tester, find.text('Juan Pérez'));

      expect(find.text(Strings.myData), findsOneWidget);
      final profile = (await tester.runAsync(
        () => data.database.select(data.database.buyerProfiles).getSingle(),
      ))!;
      expect(profile.tipoDocumentoIdentidad, '1');
      expect(profile.email, 'juan@correo.pe');

      // The QR carries what the invoice needs, and nothing else
      await tester.tap(find.byTooltip(Strings.showQr));
      await tester.pumpAndSettle();
      expect(
        utf8.decode(
          tester.widget<BarcodeWidget>(find.byType(BarcodeWidget)).data,
        ),
        'XHC1|1|12345678|Juan Pérez|juan@correo.pe',
      );
      await data.unmount(tester);
    });

    testWidgets('Mis datos as home offers issuing documents too', (
      tester,
    ) async {
      final data = TestData();
      await tester.runAsync(
        () => data.database
            .into(data.database.buyerProfiles)
            .insert(
              BuyerProfilesCompanion.insert(
                tipoDocumentoIdentidad: '1',
                numeroDocumentoIdentidad: '12345678',
                nombre: 'Juan Pérez',
              ),
            ),
      );
      await data.pump(tester, const HomePage(), settle: false);
      await data.waitFor(tester, find.text('Juan Pérez'));

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      expect(find.text(Strings.issueDocuments), findsOneWidget);
      expect(find.text(Strings.backupTitle), findsOneWidget);
      await data.unmount(tester);
    });

    testWidgets("a customer's email must be one", (tester) async {
      final data = TestData();
      await data.pump(tester, const BuyerProfileFormPage());
      await tester.enterText(
        find.widgetWithText(TextFormField, '${Strings.numeroDocumento} *'),
        '12345678',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '${Strings.nombre} *'),
        'Juan Pérez',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, Strings.email),
        'juan',
      );
      await tester.tap(find.text(Strings.save));
      await tester.pumpAndSettle();

      expect(find.text(Strings.invalidEmail), findsOneWidget);
      expect(
        (await tester.runAsync(
          () => data.database.select(data.database.buyerProfiles).get(),
        ))!,
        isEmpty,
      );
      await data.unmount(tester);
    });

    testWidgets('shows the active company in test mode, without documents', (
      tester,
    ) async {
      final data = TestData();
      await tester.runAsync(data.createCompany);
      await data.pump(tester, const HomePage(), settle: false);
      await data.waitFor(tester, find.text(Strings.noDocuments));

      expect(find.text('Empresa 20123456789'), findsOneWidget);
      expect(find.text(Strings.testMode), findsOneWidget);
      await data.unmount(tester);
    });

    Future<void> openNewDocumentSheet(
      WidgetTester tester,
      TestData data,
    ) async {
      await data.pump(tester, const HomePage(), settle: false);
      await data.waitFor(tester, find.text(Strings.noDocuments));
      await tester.tap(find.text(Strings.newDocument));
      await data.waitFor(tester, find.text(Strings.quickSale));
    }

    testWidgets('a wide window keeps the menu open beside every page', (
      tester,
    ) async {
      final data = TestData();
      await tester.runAsync(data.createCompany);
      tester.view.physicalSize = const Size(720, 1600); // 360 dp: a phone
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(data.database)],
          child: MaterialApp.router(
            // The app's, which keep pages at a readable width
            theme: ThemeData(
              pageTransitionsTheme: const ReadablePageTransitions(),
            ),
            routerConfig: buildRouter(),
          ),
        ),
      );
      await data.waitFor(tester, find.text(Strings.noDocuments));
      expect(find.byType(DrawerButton), findsOneWidget);
      expect(find.text(Strings.customers), findsNothing);

      tester.view.physicalSize = const Size(2560, 1600); // 1280 dp wide
      // The floating button leaves for the side menu
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.byType(DrawerButton), findsNothing);

      await tester.tap(find.text(Strings.customers));
      await data.waitFor(tester, find.byTooltip(Strings.newCustomer));
      expect(find.text(Strings.products), findsOneWidget);

      // Its forms open beside it too
      await tester.tap(find.text(Strings.newDocument));
      await data.waitFor(tester, find.text(Strings.quickSale));
      expect(find.byType(BottomSheet), findsNothing);
      await tester.tap(find.text(Strings.factura));
      await data.waitFor(tester, find.byType(InvoiceFormPage));
      expect(find.text(Strings.products), findsOneWidget);
      await data.unmount(tester);
    });

    testWidgets('a phone in landscape keeps one pane', (tester) async {
      final data = TestData();
      await tester.runAsync(data.createCompany);
      await data.pump(tester, const HomePage(), settle: false);
      await data.waitFor(tester, find.text(Strings.noDocuments));
      tester.view.physicalSize = const Size(1688, 780); // 844 × 390 dp
      await tester.pumpAndSettle();

      expect(find.text(Strings.selectDocument), findsNothing);
      await tester.tap(find.text(Strings.newDocument));
      await data.waitFor(tester, find.text(Strings.quickSale));
      expect(find.byType(BottomSheet), findsOneWidget);
      await data.unmount(tester);
    });

    testWidgets('Ctrl+N opens the menu of a wide window, for arrow keys', (
      tester,
    ) async {
      final data = TestData();
      await tester.runAsync(data.createCompany);
      await data.pump(tester, const HomePage(), settle: false);
      await data.waitFor(tester, find.text(Strings.noDocuments));
      tester.view.physicalSize = const Size(2000, 1600); // 1000 dp wide
      await tester.pumpAndSettle();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await data.waitFor(tester, find.text(Strings.quickSale));
      expect(find.byType(BottomSheet), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // boleta
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // factura
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await data.waitFor(tester, find.byType(InvoiceFormPage));
      expect(
        tester
            .widget<InvoiceFormPage>(find.byType(InvoiceFormPage))
            .tipoComprobante,
        '01',
      );
      await data.unmount(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('a keyboard opens and closes the new document sheet', (
      tester,
    ) async {
      final data = TestData();
      await tester.runAsync(data.createCompany);
      await data.pump(tester, const HomePage(), settle: false);
      await data.waitFor(tester, find.text(Strings.noDocuments));

      // Tab until "Nuevo comprobante" has the focus
      bool newDocumentFocused() =>
          Focus.of(tester.element(find.text(Strings.newDocument))).hasFocus;
      for (var tab = 0; tab < 20 && !newDocumentFocused(); tab++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(newDocumentFocused(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text(Strings.quickSale), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text(Strings.quickSale), findsNothing);
      expect(newDocumentFocused(), isTrue);
      await data.unmount(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('Ctrl+F searches and Ctrl+N starts a document', (tester) async {
      final data = TestData();
      await tester.runAsync(data.createCompany);
      await data.pump(tester, const HomePage(), settle: false);
      await data.waitFor(tester, find.text(Strings.noDocuments));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      final search = tester.widget<SearchBar>(find.byType(SearchBar));
      expect(search.focusNode!.hasFocus, isTrue);

      // Even while typing a search
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await data.waitFor(tester, find.text(Strings.quickSale));
      await data.unmount(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('offers no percepciones or retenciones to other companies', (
      tester,
    ) async {
      final data = TestData();
      await tester.runAsync(data.createCompany);
      await openNewDocumentSheet(tester, data);

      expect(find.text(Strings.percepcion), findsNothing);
      expect(find.text(Strings.retencion), findsNothing);
      await data.unmount(tester);
    });

    testWidgets('offers percepciones to agentes de percepción', (tester) async {
      final data = TestData();
      await tester.runAsync(() async {
        final company = await data.createCompany();
        await data.companies.update(
          company.id,
          const CompaniesCompanion(esAgentePercepcion: Value(true)),
        );
      });
      await openNewDocumentSheet(tester, data);

      expect(find.text(Strings.percepcion), findsOneWidget);
      expect(find.text(Strings.retencion), findsNothing);
      await data.unmount(tester);
    });

    for (final (orientation, size) in const [
      ('portrait', Size(360, 640)),
      ('landscape', Size(640, 360)),
    ]) {
      testWidgets(
        'shows all six options to agentes of both on a $orientation phone',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final data = TestData();
          await tester.runAsync(() async {
            final company = await data.createCompany();
            await data.companies.update(
              company.id,
              const CompaniesCompanion(
                esAgentePercepcion: Value(true),
                esAgenteRetencion: Value(true),
              ),
            );
          });
          await openNewDocumentSheet(tester, data);
          // Let the sheet finish sliding in
          await tester.pump(const Duration(seconds: 1));

          expect(tester.takeException(), isNull);
          expect(find.text(Strings.quickSale).hitTestable(), findsOneWidget);
          await tester.ensureVisible(find.text(Strings.retencion));
          expect(find.text(Strings.retencion).hitTestable(), findsOneWidget);
          await data.unmount(tester);
        },
      );
    }
  });

  testWidgets('ReportsPage shows an empty month', (tester) async {
    final data = TestData();
    final company = (await tester.runAsync(data.createCompany))!;
    await data.pump(tester, ReportsPage(company), settle: false);
    await data.waitFor(tester, find.text(Strings.noSales));
    await data.unmount(tester);
  });

  group('BackupPage', () {
    testWidgets('exports the active company alone, and imports companies', (
      tester,
    ) async {
      final data = TestData();
      await tester.runAsync(data.createCompany);
      await data.pump(tester, const BackupPage(), settle: false);
      await data.waitFor(
        tester,
        find.text(Strings.exportCompany('Empresa 20123456789')),
      );
      expect(find.text(Strings.importCompanies), findsOneWidget);
      await data.unmount(tester);
    });

    testWidgets('says no backup was made yet', (tester) async {
      final data = TestData();
      await data.pump(tester, const BackupPage(), settle: false);
      await data.waitFor(tester, find.text(Strings.noBackupYet));
      await data.unmount(tester);
    });

    testWidgets('needs a password of 8 characters, typed twice', (
      tester,
    ) async {
      final data = TestData();
      await data.pump(tester, const BackupPage(), settle: false);
      await data.waitFor(tester, find.text(Strings.noBackupYet));

      await tester.enterText(
        find.widgetWithText(TextFormField, '${Strings.backupPassword} *'),
        'short',
      );
      await tester.tap(find.text(Strings.createBackup));
      await tester.pump();
      expect(find.text(Strings.backupPasswordTooShort), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, '${Strings.backupPassword} *'),
        'long enough',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          '${Strings.backupPasswordConfirmation} *',
        ),
        'something else',
      );
      await tester.tap(find.text(Strings.createBackup));
      await tester.pump();
      expect(find.text(Strings.backupPasswordTooShort), findsNothing);
      expect(find.text(Strings.passwordsDiffer), findsOneWidget);
      await data.unmount(tester);
    });

    testWidgets('shows when the last backup was made', (tester) async {
      final data = TestData();
      final last = DateTime.utc(2026, 11, 2, 15);
      await tester.runAsync(
        () => data.database.setSetting(lastBackupKey, last.toIso8601String()),
      );
      await data.pump(tester, const BackupPage(), settle: false);
      final date = const DefaultMaterialLocalizations().formatMediumDate(
        last.toLocal(),
      );
      await data.waitFor(tester, find.text(Strings.lastBackup(date)));
      expect(find.text(Strings.noBackupYet), findsNothing);
      await data.unmount(tester);
    });
  });

  testWidgets("DocumentDetailPage says when the document isn't here", (
    tester,
  ) async {
    final data = TestData();
    await data.pump(
      tester,
      const DocumentDetailPage(documentId: 'missing'),
      settle: false,
    );
    await data.waitFor(tester, find.text(Strings.documentNotFound));
    await data.unmount(tester);
  });
}
