import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../catalogs.dart';
import '../../data/database.dart';
import '../../src/rust/api/ruc.dart';
import '../../strings.dart';
import '../../widgets/form_widgets.dart';
import '../../widgets/page_list_view.dart';
import '../customer/customer_qr.dart';
import 'buyer_profile_repository.dart';

/// Creates or edits the user's own data as a customer: only what the QR
/// carries (docs/customer-qr.md)
class BuyerProfileFormPage extends ConsumerStatefulWidget {
  const BuyerProfileFormPage({super.key, this.profile});

  final BuyerProfile? profile;

  @override
  ConsumerState<BuyerProfileFormPage> createState() =>
      _BuyerProfileFormPageState();
}

class _BuyerProfileFormPageState extends ConsumerState<BuyerProfileFormPage> {
  /// Whether the user typed something, to ask before leaving
  bool _edited = false;

  final _form = GlobalKey<FormState>();
  late String _tipo = widget.profile?.tipoDocumentoIdentidad ?? '1';
  late final _numero = TextEditingController(
    text: widget.profile?.numeroDocumentoIdentidad,
  );
  late final _nombre = TextEditingController(text: widget.profile?.nombre);
  late final _email = TextEditingController(text: widget.profile?.email);

  /// The QR's document types: every one but "doc. tributario no
  /// domiciliado", which a customer in Peru doesn't show
  static final _tipos = {
    for (final MapEntry(:key, :value)
        in Catalogs.tiposDocumentoIdentidad.entries)
      if (key != '0') key: value,
  };

  @override
  void dispose() {
    _numero.dispose();
    _nombre.dispose();
    _email.dispose();
    super.dispose();
  }

  bool get _numeric => _tipo == '6' || _tipo == '1';

  String? _validateNumero(String numero) {
    final length = Catalogs.numeroDocumentoLength[_tipo] ?? 15;
    return switch (_tipo) {
      '6' => isRuc(digits: numero) ? null : Strings.invalidRuc,
      '1' => RegExp(r'^\d{8}$').hasMatch(numero) ? null : Strings.invalidDni,
      _ =>
        CustomerQr.isValidNumero(_tipo, numero.toUpperCase())
            ? null
            : Strings.invalidNumeroDocumento(length),
    };
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final repository = ref.read(buyerProfileRepositoryProvider);
    final numero = _numero.text.trim().toUpperCase();
    final duplicate = await repository.findByDocument(_tipo, numero);
    final existing = widget.profile;
    if (duplicate != null && duplicate.id != existing?.id) {
      if (mounted) showMessage(context, Strings.profileExists);
      return;
    }
    final profile = BuyerProfilesCompanion(
      tipoDocumentoIdentidad: Value(_tipo),
      numeroDocumentoIdentidad: Value(numero),
      nombre: Value(_nombre.text.trim()),
      email: Value(optionalText(_email)),
    );
    if (existing == null) {
      await repository.create(profile);
    } else {
      await repository.update(existing.id, profile);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.profile;
    return UnsavedChangesGuard(
      dirty: _edited,
      child: Scaffold(
        appBar: AppBar(
          title: Text(existing == null ? Strings.newProfile : Strings.profile),
          actions: [
            if (existing != null)
              DeleteButton(
                message: Strings.deleteProfileConfirm,
                onDelete: () => ref
                    .read(buyerProfileRepositoryProvider)
                    .delete(existing.id),
              ),
            SaveButton(onPressed: _save),
          ],
        ),
        body: Form(
          onChanged: _edited ? null : () => setState(() => _edited = true),
          key: _form,
          child: PageListView(
            children: [
              const RequiredFieldsLegend(),
              CatalogDropdown(
                label: Strings.tipoDocumentoIdentidad,
                value: _tipo,
                options: _tipos,
                onChanged: (tipo) {
                  setState(() => _tipo = tipo!);
                  if (_numero.text.isNotEmpty) _form.currentState!.validate();
                },
              ),
              FormTextField(
                _numero,
                Strings.numeroDocumento,
                key: ValueKey(_tipo),
                required: true,
                digitsOnly: _numeric,
                maxLength: Catalogs.numeroDocumentoLength[_tipo],
                validator: _validateNumero,
              ),
              FormTextField(
                _nombre,
                Strings.nombre,
                required: true,
                validator: (nombre) =>
                    nombre.runes.length <= CustomerQr.maxNombreLength
                    ? null
                    : Strings.invalidValue,
              ),
              FormTextField(
                _email,
                Strings.email,
                helperText: Strings.qrEmailHelp,
                keyboardType: TextInputType.emailAddress,
                validator: (email) =>
                    email.isEmpty || CustomerQr.isValidEmail(email)
                    ? null
                    : Strings.invalidEmail,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
