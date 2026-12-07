import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_log.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../notifications.dart';
import '../../src/rust/api/error.dart';
import '../../strings.dart';
import '../../widgets/form_widgets.dart';
import '../delivery/delivery_service.dart';
import '../delivery/email_sender.dart';
import '../delivery/email_settings_page.dart';
import '../pdf/document_view.dart';
import '../pdf/pdf_templates.dart';
import 'document_detail_page.dart';
import 'document_repository.dart';
import 'document_service.dart';
import 'document_status.dart';
import 'draft_problem.dart';
import 'invoice_draft.dart';

/// Why a document couldn't be issued, in Spanish
String issueErrorMessage(Object error) => switch (error) {
  InvalidDraftError(:final problem) => draftProblemMessage(problem),
  MissingCertificateError() => Strings.missingCertificate,
  ExpiredCertificateError() => Strings.expiredCertificate,
  BridgeError(:final message) => documentErrorMessage(message),
  _ => Strings.unexpectedError,
};

/// Issues [draft] and sends it (waiting at most 30 s; the outbox finishes
/// slow sends), then emails it to a customer who showed their QR with an
/// email. Shows why when it can't be issued and returns `null`; [delivery]
/// says what happened to the email, if one was due.
Future<({String id, DocumentStatus status, String? delivery})?> issueDocument(
  BuildContext context,
  WidgetRef ref, {
  required Company company,
  required Serie serie,
  required DocumentDraft draft,
}) async {
  final service = ref.read(documentServiceProvider);
  // Read now: the form may be closed by the time SUNAT answers
  final database = ref.read(databaseProvider);
  final deliveries = ref.read(deliveryServiceProvider);
  final documents = ref.read(documentRepositoryProvider);
  final String id;
  try {
    id = await service.emit(company: company, serie: serie, draft: draft);
  } on Object catch (error) {
    if (context.mounted) showMessage(context, issueErrorMessage(error));
    return null;
  }
  final status = await service
      .send(id)
      .timeout(
        const Duration(seconds: 30),
        onTimeout: () => DocumentStatus.pendingSend,
      );
  if (status == DocumentStatus.pendingSend ||
      status == DocumentStatus.inProgress) {
    // SUNAT's answer may come in the background: ask to notify it
    unawaited(
      Notifications.requestPermissionOnce(database)
          .catchError((Object error) => AppLog.error('Notifications', error)),
    );
  }
  final delivery = await _emailScannedCustomer(
    deliveries,
    documents,
    company: company,
    documentId: id,
    customer: draft.customer,
  );
  return (id: id, status: status, delivery: delivery);
}

/// How long issuing waits for the email to a customer who showed their QR
const _emailWait = Duration(seconds: 20);

/// Emails the document to [customer] when they showed their QR with an
/// email (docs/DESIGN.md §15.1); what to tell the user, or `null` when
/// nothing was due. Pending documents go too (the email says so); rejected
/// ones, with no valid printed view, don't. A slow send isn't waited for
/// past [_emailWait]: the seller has a customer at the counter.
Future<String?> _emailScannedCustomer(
  DeliveryService deliveries,
  DocumentRepository documents, {
  required Company company,
  required String documentId,
  required DraftCustomer customer,
}) async {
  final to = customer.email;
  if (!customer.scanned || to == null) return null;
  try {
    final document = await documents.find(documentId);
    if (!hasPrintedView(document)) return Strings.notEmailedInvalid;
    var late = false;
    await deliveries
        .email(
          company: company,
          document: document,
          to: to,
          template: pdfTemplates.first,
        )
        .timeout(_emailWait, onTimeout: () => late = true);
    return late ? Strings.emailStillSending(to) : Strings.emailedToCustomer(to);
  } on EmailNotConfiguredError {
    return Strings.notEmailedNoAccount;
  } on EmailException catch (error) {
    return Strings.notEmailed(emailErrorMessage(error.error));
  } on Object catch (error, stack) {
    AppLog.error('Delivery', error, stack);
    return Strings.notEmailedFailed;
  }
}

/// Issues [draft], shows what happened, and then opens the document or
/// closes the form
Future<void> issueAndShowResult(
  BuildContext context,
  WidgetRef ref, {
  required Company company,
  required Serie serie,
  required DocumentDraft draft,
}) async {
  final issued = await issueDocument(
    context,
    ref,
    company: company,
    serie: serie,
    draft: draft,
  );
  if (issued == null || !context.mounted) return;
  final view = await showEmitResult(
    context,
    issued.status,
    delivery: issued.delivery,
  );
  if (!context.mounted) return;
  final navigator = Navigator.of(context);
  if (view ?? false) {
    unawaited(
      navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => DocumentDetailPage(documentId: issued.id),
        ),
      ),
    );
  } else {
    navigator.pop();
  }
}

/// Shows [EmitResultSheet]; `true` when the user wants to see the document
Future<bool?> showEmitResult(
  BuildContext context,
  DocumentStatus status, {
  String doneLabel = Strings.done,
  String? delivery,
}) => showModalBottomSheet<bool>(
  context: context,
  // As tall as it needs, past the default 9/16 height cap
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) =>
      EmitResultSheet(status: status, doneLabel: doneLabel, delivery: delivery),
);

/// What happened right after issuing: the document's status and next steps.
/// Pops `true` to view the document.
class EmitResultSheet extends StatelessWidget {
  const EmitResultSheet({
    super.key,
    required this.status,
    this.doneLabel = Strings.done,
    this.delivery,
  });

  final DocumentStatus status;
  final String doneLabel;

  /// What happened to the email to the customer, if one was due
  final String? delivery;

  @override
  Widget build(BuildContext context) {
    final color = status.color(context);
    // A modal sheet reaches the bottom of the screen, behind the navigation bar
    return SafeArea(
      // Scrolls on short screens, e.g. a phone in landscape
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(status.icon, size: 48, color: color),
            const SizedBox(height: 8),
            Text(
              status.label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: color),
            ),
            const SizedBox(height: 8),
            Text(status.help, textAlign: TextAlign.center),
            if (delivery case final delivery?) ...[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.email, size: 20),
                  const SizedBox(width: 8),
                  Flexible(child: Text(delivery, textAlign: TextAlign.center)),
                ],
              ),
            ],
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text(Strings.viewDocument),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(doneLabel),
            ),
          ],
        ),
      ),
    );
  }
}
