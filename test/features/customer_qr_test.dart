import 'package:flutter_test/flutter_test.dart';
import 'package:xhandler_mobile/features/customer/customer_qr.dart';
import 'package:xhandler_mobile/features/customer/scan_customer_page.dart';
import 'package:xhandler_mobile/strings.dart';

void main() {
  group('CustomerQr', () {
    test('encodes the spec examples', () {
      expect(
        const CustomerQr(
          tipoDocumentoIdentidad: '6',
          numeroDocumentoIdentidad: '20123456789',
          nombre: 'MI EMPRESA S.A.C.',
          email: 'compras@miempresa.pe',
        ).encode(),
        'XHC1|6|20123456789|MI EMPRESA S.A.C.|compras@miempresa.pe',
      );
      expect(
        const CustomerQr(
          tipoDocumentoIdentidad: '1',
          numeroDocumentoIdentidad: '12345678',
          nombre: 'JUAN PÉREZ',
        ).encode(),
        'XHC1|1|12345678|JUAN PÉREZ',
      );
    });

    test('a | or line break in a field becomes a space', () {
      expect(
        const CustomerQr(
          tipoDocumentoIdentidad: '1',
          numeroDocumentoIdentidad: '12345678',
          nombre: 'A|B\nC ',
          email: '  ',
        ).encode(),
        'XHC1|1|12345678|A B C',
      );
    });

    test('decodes what it encodes', () {
      final qr = CustomerQr.decode(
        'XHC1|6|20123456789|MI EMPRESA S.A.C.|compras@miempresa.pe',
      )!;
      expect(qr.tipoDocumentoIdentidad, '6');
      expect(qr.numeroDocumentoIdentidad, '20123456789');
      expect(qr.nombre, 'MI EMPRESA S.A.C.');
      expect(qr.email, 'compras@miempresa.pe');
      expect(CustomerQr.decode('XHC1|1|12345678|JUAN PÉREZ')!.email, isNull);
    });

    test('trims fields, upper-cases the number and ignores later fields', () {
      final qr = CustomerQr.decode(' XHC1| 7 | ab123 | Ana  |  | algo nuevo')!;
      expect(qr.tipoDocumentoIdentidad, '7');
      expect(qr.numeroDocumentoIdentidad, 'AB123');
      expect(qr.nombre, 'Ana');
      expect(qr.email, isNull);
    });

    test('rejects what isn\'t a well-formed customer QR', () {
      for (final text in [
        '',
        'https://example.com',
        'XHC2|1|12345678|JUAN',
        'XHC1|1|12345678',
        'XHC1|9|12345678|JUAN',
        'XHC1|1|1234567|JUAN',
        'XHC1|6|2012345678|EMPRESA',
        'XHC1|4|ABC-123|JUAN',
        'XHC1|0|-|CLIENTES VARIOS',
        'XHC1|1|12345678| ',
        'XHC1|1|12345678|${'A' * 251}',
        'XHC1|1|12345678|JUAN|no es correo',
        // A SUNAT QR of a printed document isn't a customer's
        '20123456789|01|F001|1|18.00|118.00|2026-12-06|6|20100070970|abc=|',
      ]) {
        expect(CustomerQr.decode(text), isNull, reason: text);
      }
    });

    test('its customer is marked scanned, and its email isn\'t in the '
        'document', () {
      final customer = CustomerQr.decode(
        'XHC1|1|12345678|JUAN PÉREZ|juan@correo.pe',
      )!.toDraftCustomer();
      expect(customer.scanned, isTrue);
      expect(customer.email, 'juan@correo.pe');
      expect(customer.toJson(), {
        'tipo_documento_identidad': '1',
        'numero_documento_identidad': '12345678',
        'nombre': 'JUAN PÉREZ',
      });
    });
  });

  group('scannedCustomerProblem', () {
    bool validRuc(String ruc) => ruc == '20123456789';

    test('takes a customer QR, facturas only with a valid RUC', () {
      const dni = 'XHC1|1|12345678|JUAN PÉREZ';
      const ruc = 'XHC1|6|20123456789|MI EMPRESA S.A.C.';
      const badRuc = 'XHC1|6|20123456788|MI EMPRESA S.A.C.';
      expect(
        scannedCustomerProblem(dni, forFactura: false, validRuc: validRuc),
        isNull,
      );
      expect(
        scannedCustomerProblem(ruc, forFactura: true, validRuc: validRuc),
        isNull,
      );
      expect(
        scannedCustomerProblem(dni, forFactura: true, validRuc: validRuc),
        Strings.facturaNeedsRuc,
      );
      expect(
        scannedCustomerProblem(badRuc, forFactura: false, validRuc: validRuc),
        Strings.notCustomerQr,
      );
      expect(
        scannedCustomerProblem(
          'otra cosa',
          forFactura: false,
          validRuc: validRuc,
        ),
        Strings.notCustomerQr,
      );
    });
  });
}
