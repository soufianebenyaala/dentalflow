import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:drift/drift.dart';

/// What issued invoices are worth and what was paid.
///
/// It adds up the lines and the payments instead of reading the totals of the
/// server: these are not known yet for what was made offline. A payment that
/// the server refused does not count.
class InvoiceLedger {
  const InvoiceLedger(this._db);

  final AppDatabase _db;

  /// To watch for any of these amounts.
  static Set<ResultSetImplementation<dynamic, dynamic>> tables(
    AppDatabase db,
  ) => {db.invoices, db.invoiceItems, db.payments, db.syncQueue};

  static const _total =
      '(SELECT COALESCE(SUM(l.quantity * l.unit_price_millimes), 0) '
      'FROM invoice_items l WHERE l.invoice_id = i.id AND l.deleted_at IS NULL)';
  static const _paid =
      '(SELECT COALESCE(SUM(p.amount_millimes), 0) FROM payments p '
      'WHERE p.invoice_id = i.id AND NOT EXISTS (SELECT 1 FROM sync_queue q '
      "WHERE q.entity_table = 'payments' AND q.entity_id = p.id "
      "AND q.status = 'rejected'))";
  static const _issued =
      'FROM invoices i WHERE i.practice_id = ?1 '
      "AND i.status = 'issued' AND i.deleted_at IS NULL";

  /// What is left to pay, by patient. Everyone, or only [patientId].
  Future<Map<String, Money>> duesByPatient(
    String practiceId, {
    String? patientId,
  }) => _sums(
    'SELECT i.patient_id AS id, SUM($_total - $_paid) AS amount $_issued '
    'AND (?2 IS NULL OR i.patient_id = ?2) GROUP BY i.patient_id',
    [Variable(practiceId), Variable(patientId)],
  );

  /// What was paid, by treatment plan.
  Future<Map<String, Money>> paidByPlan(String practiceId) => _sums(
    'SELECT i.plan_id AS id, SUM($_paid) AS amount $_issued '
    'AND i.plan_id IS NOT NULL GROUP BY i.plan_id',
    [Variable(practiceId)],
  );

  Future<Map<String, Money>> _sums(
    String sql,
    List<Variable<Object>> variables,
  ) async => {
    for (final row in await _db.customSelect(sql, variables: variables).get())
      row.read<String>('id'): Money(row.read('amount')),
  };
}
