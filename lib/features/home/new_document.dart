import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../platform.dart';
import '../../strings.dart';
import '../despatch/despatch_advice_form_page.dart';
import '../document/invoice_form_page.dart';
import '../document/perception_retention_form_page.dart';
import '../document/quick_sale_page.dart';

typedef NewDocument = ({IconData icon, String title, String help, Widget page});

/// The documents "Nuevo comprobante" offers
List<NewDocument> newDocuments(Company company) => [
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

/// "Nuevo comprobante": asks which document to make, and [open]s its form.
/// With a [menu] (wide windows) the choices drop down under the button;
/// without, they slide up in a sheet.
class NewDocumentButton extends StatelessWidget {
  const NewDocumentButton(
    this.company, {
    super.key,
    required this.open,
    this.menu,
  });

  final Company company;
  final ValueChanged<Widget> open;
  final MenuController? menu;

  /// Opens or closes [menu], e.g. from a keyboard shortcut
  static void toggle(MenuController menu) =>
      menu.isOpen ? menu.close() : menu.open();

  @override
  Widget build(BuildContext context) {
    final menu = this.menu;
    final button = FloatingActionButton.extended(
      onPressed: menu == null
          ? () => showNewDocumentSheet(context, company, open)
          : () => toggle(menu),
      // Hovering tells a keyboard's shortcut
      tooltip: isDesktop
          ? '${Strings.newDocument} '
                '(${shortcutLabel(LogicalKeyboardKey.keyN)})'
          : null,
      icon: const Icon(Icons.add),
      label: const Text(Strings.newDocument),
    );
    if (menu == null) return button;
    return MenuAnchor(
      controller: menu,
      menuChildren: [
        for (final (index, document) in newDocuments(company).indexed)
          MenuItemButton(
            // So arrow keys work right after Ctrl+N
            autofocus: index == 0,
            leadingIcon: Icon(document.icon),
            onPressed: () => open(document.page),
            child: Text(document.title),
          ),
      ],
      child: button,
    );
  }
}

/// The choices of [NewDocumentButton] in a sheet, e.g. for a keyboard
/// shortcut on a phone-sized window
Future<void> showNewDocumentSheet(
  BuildContext context,
  Company company,
  ValueChanged<Widget> open,
) => showModalBottomSheet<void>(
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
          for (final document in newDocuments(company))
            ListTile(
              leading: Icon(document.icon),
              title: Text(document.title),
              subtitle: Text(document.help),
              onTap: () {
                Navigator.pop(sheetContext);
                open(document.page);
              },
            ),
        ],
      ),
    ),
  ),
);
