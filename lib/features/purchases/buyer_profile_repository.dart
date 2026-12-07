import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import '../customer/customer_qr.dart';

/// The user's own data as a customer ("Mis datos")
class BuyerProfileRepository {
  BuyerProfileRepository(this._db);

  final AppDatabase _db;

  Stream<List<BuyerProfile>> watchAll() =>
      (_db.select(_db.buyerProfiles)
            ..where((p) => p.deletedAt.isNull())
            ..orderBy([(p) => OrderingTerm(expression: p.createdAt)]))
          .watch();

  Future<BuyerProfile?> findByDocument(String tipo, String numero) =>
      (_db.select(_db.buyerProfiles)..where(
            (p) =>
                p.deletedAt.isNull() &
                p.tipoDocumentoIdentidad.equals(tipo) &
                p.numeroDocumentoIdentidad.equals(numero),
          ))
          .getSingleOrNull();

  Future<BuyerProfile> create(BuyerProfilesCompanion profile) =>
      _db.into(_db.buyerProfiles).insertReturning(profile);

  Future<void> update(String id, BuyerProfilesCompanion changes) =>
      _db.updateRow(_db.buyerProfiles, id, changes);

  /// Deleted for real, not soft-deleted: it's the user's personal data
  /// (Ley 29733) and never synced
  Future<void> delete(String id) =>
      (_db.delete(_db.buyerProfiles)..where((p) => p.id.equals(id))).go();
}

/// What the profile's QR shows
extension BuyerProfileQr on BuyerProfile {
  CustomerQr get qr => CustomerQr(
    tipoDocumentoIdentidad: tipoDocumentoIdentidad,
    numeroDocumentoIdentidad: numeroDocumentoIdentidad,
    nombre: nombre,
    email: email,
  );
}

final buyerProfileRepositoryProvider = Provider(
  (ref) => BuyerProfileRepository(ref.watch(databaseProvider)),
);

final buyerProfilesProvider = StreamProvider(
  (ref) => ref.watch(buyerProfileRepositoryProvider).watchAll(),
);
