import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/dashboard/domain/activity.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:drift/drift.dart';

class LocalActivityRepository implements ActivityRepository {
  const LocalActivityRepository(this._workspace);

  final AccountWorkspace _workspace;

  static const _queries = {
    // A payment that was reversed or refused says nothing useful here.
    ActivityKind.payment:
        "SELECT 'payment' AS kind, p.id, i.patient_id, p.paid_at AS at, "
        'p.amount_millimes AS amount, NULL AS document '
        'FROM payments p JOIN invoices i ON i.id = p.invoice_id '
        'WHERE p.practice_id = ?1 AND p.reverses_id IS NULL '
        'AND NOT EXISTS (SELECT 1 FROM payments r WHERE r.reverses_id = p.id) '
        'AND NOT EXISTS (SELECT 1 FROM sync_queue q '
        "WHERE q.entity_table = 'payments' AND q.entity_id = p.id "
        "AND q.status = 'rejected')",
    ActivityKind.prescription:
        "SELECT 'prescription' AS kind, id, patient_id, "
        'COALESCE(finalized_at, updated_at) AS at, '
        'NULL AS amount, NULL AS document FROM prescriptions '
        "WHERE practice_id = ?1 AND status = 'finalized' AND deleted_at IS NULL",
    ActivityKind.document:
        "SELECT 'document' AS kind, id, patient_id, created_at AS at, "
        'NULL AS amount, kind AS document FROM documents '
        'WHERE practice_id = ?1 AND deleted_at IS NULL',
  };

  @override
  Stream<List<Activity>> watchLatest(
    String practiceId, {
    required Set<ActivityKind> kinds,
    int limit = 3,
  }) {
    if (kinds.isEmpty) return Stream.value(const []);
    final db = _workspace.services.database;
    final all = kinds.map((kind) => _queries[kind]).join(' UNION ALL ');
    return db
        .customSelect(
          'SELECT a.*, patients.full_name FROM ($all) a '
          'JOIN patients ON patients.id = a.patient_id '
          'WHERE a.at IS NOT NULL ORDER BY a.at DESC LIMIT ?2',
          variables: [Variable(practiceId), Variable(limit)],
          readsFrom: {
            db.patients,
            db.payments,
            db.invoices,
            db.prescriptions,
            db.documents,
            db.syncQueue,
          },
        )
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              Activity(
                id: row.read('id'),
                kind: ActivityKind.values.byName(row.read('kind')),
                patientId: row.read('patient_id'),
                patientName: row.read('full_name'),
                at: DateTime.fromMicrosecondsSinceEpoch(
                  row.read('at'),
                  isUtc: true,
                ),
                amount: switch (row.readNullable<int>('amount')) {
                  null => null,
                  final millimes => Money(millimes),
                },
                document: DocumentKind.values
                    .asNameMap()[row.readNullable<String>('document')],
              ),
          ],
        );
  }
}
