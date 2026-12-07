import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../src/rust/api/ruc.dart';
import '../../strings.dart';
import '../../widgets/form_widgets.dart';
import '../document/invoice_draft.dart';
import 'customer_qr.dart';

/// Whether this device can scan customers' QRs: the scanner has no Linux or
/// Windows camera support
bool get canScanCustomerQr =>
    !kIsWeb &&
    switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => true,
      _ => false,
    };

/// Why a scanned text can't be the invoice's customer, or `null` when it
/// can: a customer QR (docs/customer-qr.md) with a valid RUC, and a RUC for
/// facturas
String? scannedCustomerProblem(
  String text, {
  required bool forFactura,
  bool Function(String digits) validRuc = _validRuc,
}) {
  final qr = CustomerQr.decode(text);
  if (qr == null) return Strings.notCustomerQr;
  final ruc = qr.tipoDocumentoIdentidad == '6';
  if (ruc && !validRuc(qr.numeroDocumentoIdentidad)) {
    return Strings.notCustomerQr;
  }
  if (forFactura && !ruc) return Strings.facturaNeedsRuc;
  return null;
}

bool _validRuc(String digits) => isRuc(digits: digits);

/// Scans a customer's QR and pops their [DraftCustomer], used for this
/// invoice only: never saved in the customer list (docs/DESIGN.md §15.1)
class ScanCustomerPage extends StatefulWidget {
  const ScanCustomerPage({super.key, required this.forFactura});

  /// Facturas need a customer with a RUC
  final bool forFactura;

  @override
  State<ScanCustomerPage> createState() => _ScanCustomerPageState();
}

class _ScanCustomerPageState extends State<ScanCustomerPage>
    with WidgetsBindingObserver {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );

  /// The last text that couldn't be used, so its message shows once while
  /// the camera keeps seeing it
  String? _rejected;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    // With its own controller the scanner doesn't follow the app's
    // lifecycle: release the camera in the background, take it back after
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.hasCameraPermission) return;
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_controller.start());
      case AppLifecycleState.inactive:
        unawaited(_controller.stop());
      case AppLifecycleState.detached ||
          AppLifecycleState.hidden ||
          AppLifecycleState.paused:
        return;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller.dispose());
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final barcode in capture.barcodes) {
      final text = barcode.rawValue;
      if (text == null || text == _rejected) continue;
      final problem = scannedCustomerProblem(
        text,
        forFactura: widget.forFactura,
      );
      if (problem != null) {
        _rejected = text;
        showMessage(context, problem);
        continue;
      }
      _done = true;
      Navigator.of(context).pop(CustomerQr.decode(text)!.toDraftCustomer());
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.scanCustomerQr)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (context, _) => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    Strings.cameraUnavailable,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          const SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                Strings.scanCustomerQrHelp,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
