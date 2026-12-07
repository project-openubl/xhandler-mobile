import '../../catalogs.dart';
import '../document/invoice_draft.dart';

/// A customer's QR: what an invoice needs to identify them, shown on their
/// phone and scanned by the seller's (docs/customer-qr.md). Nothing else:
/// no address.
class CustomerQr {
  const CustomerQr({
    required this.tipoDocumentoIdentidad,
    required this.numeroDocumentoIdentidad,
    required this.nombre,
    this.email,
  });

  /// Format and version, the first field
  static const prefix = 'XHC1';

  static const _separator = '|';

  /// Longest name or razón social accepted
  static const maxNombreLength = 250;

  /// Longest email accepted (RFC 5321's path limit)
  static const maxEmailLength = 254;

  /// Catalog 6
  final String tipoDocumentoIdentidad;
  final String numeroDocumentoIdentidad;
  final String nombre;

  /// Where the seller sends the invoice; without one, nothing is sent
  final String? email;

  /// The QR's text. A `|` or line break in a field becomes a space: fields
  /// can't hold them.
  String encode() {
    String clean(String field) =>
        field.replaceAll(RegExp(r'[|\r\n]'), ' ').trim();
    final email = this.email;
    return [
      prefix,
      clean(tipoDocumentoIdentidad),
      clean(numeroDocumentoIdentidad),
      clean(nombre),
      if (email != null && email.trim().isNotEmpty) clean(email),
    ].join(_separator);
  }

  /// Reads a QR's text; `null` when it isn't a customer QR or its data is
  /// wrong. RUCs are checked by length only: the caller checks their
  /// verification digit. Fields after the email are ignored, so later
  /// revisions of version 1 can add optional ones.
  static CustomerQr? decode(String text) {
    final fields = text.trim().split(_separator);
    if (fields.length < 4 || fields.first != prefix) return null;
    final tipo = fields[1].trim();
    final numero = fields[2].trim().toUpperCase();
    final nombre = fields[3].trim();
    final email = fields.length > 4 && fields[4].trim().isNotEmpty
        ? fields[4].trim()
        : null;
    if (!isValidNumero(tipo, numero) ||
        nombre.isEmpty ||
        nombre.runes.length > maxNombreLength ||
        (email != null && !isValidEmail(email))) {
      return null;
    }
    return CustomerQr(
      tipoDocumentoIdentidad: tipo,
      numeroDocumentoIdentidad: numero,
      nombre: nombre,
      email: email,
    );
  }

  /// Whether [numero] is well formed for document type [tipo] (catalog 6).
  /// "Clientes varios" (`0` with `-`) isn't a customer to show a QR for.
  static bool isValidNumero(String tipo, String numero) {
    final length = Catalogs.numeroDocumentoLength[tipo];
    return switch (tipo) {
      '6' => RegExp(r'^\d{11}$').hasMatch(numero),
      '1' => RegExp(r'^\d{8}$').hasMatch(numero),
      _ when length != null => RegExp(
        '^[A-Za-z0-9]{1,$length}\$',
      ).hasMatch(numero),
      _ => false,
    };
  }

  /// Stricter than the app's other email check (`isEmail`): a QR's email
  /// can't hold a `|`, which separates its fields
  static bool isValidEmail(String email) =>
      email.length <= maxEmailLength &&
      RegExp(r'^[^@\s|]+@[^@\s|]+\.[^@\s|]+$').hasMatch(email);

  /// The invoice's customer. Marked [DraftCustomer.scanned], so the invoice
  /// is emailed to [email] once issued.
  DraftCustomer toDraftCustomer() => DraftCustomer(
    tipoDocumentoIdentidad: tipoDocumentoIdentidad,
    numeroDocumentoIdentidad: numeroDocumentoIdentidad,
    nombre: nombre,
    email: email,
    scanned: true,
  );
}
