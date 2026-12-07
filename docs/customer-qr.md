# Customer QR, version 1 (`XHC1`)

An open format for a customer to show, on their phone, the data an electronic invoice
(comprobante de pago electrónico, SUNAT, Peru) needs to identify them, so the seller
scans it instead of typing it. Anyone may implement it, in any software, free of charge.

This specification is licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/);
the reference implementation is `lib/features/customer/customer_qr.dart`, with the RUC
verification digit checked in `lib/features/customer/scan_customer_page.dart` (Apache-2.0).

## Content

A QR code (ISO/IEC 18004) whose content is UTF-8 text: fields separated by `|` (U+007C).

```
XHC1|<tipo>|<numero>|<nombre>[|<email>]
```

| # | Field | Required | Content |
|---|---|---|---|
| 1 | Format | Yes | Exactly `XHC1` |
| 2 | `tipo` | Yes | Identity document type, SUNAT catalog 06: `6` RUC, `1` DNI, `4` carnet de extranjería, `7` pasaporte, `A` cédula diplomática, `0` doc. tributario no domiciliado |
| 3 | `numero` | Yes | The document's number: RUC 11 digits (valid verification digit), DNI 8 digits; other types letters and digits, at most 12 (`4`, `7`) or 15 (`A`, `0`) |
| 4 | `nombre` | Yes | Full name, or razón social for a RUC; 1 to 250 characters |
| 5 | `email` | No | Where the seller sends the invoice; at most 254 characters. Absent or empty: the seller sends nothing |

Examples:

```
XHC1|6|20123456789|MI EMPRESA S.A.C.|compras@miempresa.pe
XHC1|1|12345678|JUAN PÉREZ
```

Only what identifies the customer on the invoice is included: no address, phone or
anything else.

## Rules

Encoders:

- write the fields in order, without leading or trailing spaces;
- replace any `|`, carriage return or line feed inside a field with a space (fields
  can't contain them; there is no escaping);
- omit field 5, and its separator, when there's no email;
- use byte mode and error correction level M or higher.

Decoders:

- reject the content unless field 1 is exactly `XHC1` and fields 2 to 4 are present;
- trim spaces around each field and upper-case `numero`;
- reject an unknown `tipo`, a malformed `numero` (including a RUC whose verification
  digit is wrong), an empty `nombre` or one over 250 characters, and a malformed email;
- ignore fields after the fifth, which later revisions of version 1 may add as optional
  fields. A change old decoders can't safely ignore gets a new format, `XHC2`.

## Privacy

The QR holds personal data (Ley 29733). The customer chooses to show it and what it
carries. A seller's software should use it for the invoice being issued only, and not
keep it elsewhere, such as in its customer list: the invoice itself carries the
customer's document and name, as SUNAT requires.
