import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/dashboard/data/local_activity_repository.dart';
import 'package:dentalflow/features/dashboard/domain/activity.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../../support/offline_account.dart';
import '../../support/sync_harness.dart';

void main() {
  test('tells what was done, the latest first, within the access', () async {
    final account = await OfflineAccount.open();
    addTearDown(account.close);
    final db = account.db;
    await account.addPatient('p1', 'Amira Ben Salah');
    DateTime at(int hour) => DateTime.utc(2027, 1, 11, hour);
    await db
        .into(db.invoices)
        .insert(
          InvoicesCompanion.insert(
            id: 'i',
            practiceId: practiceId,
            patientId: 'p1',
            invoiceDate: at(0),
          ),
        );
    Future<void> pay(String id, int hour, {String? reverses}) => db
        .into(db.payments)
        .insert(
          PaymentsCompanion.insert(
            id: id,
            practiceId: practiceId,
            invoiceId: 'i',
            amountMillimes: reverses == null ? 100000 : -100000,
            method: 'cash',
            paidAt: at(hour),
            reversesId: Value(reverses),
          ),
        );
    await pay('kept', 9);
    await pay('mistake', 12);
    await pay('reversal', 13, reverses: 'mistake');
    for (final (id, status) in [('rx', 'finalized'), ('draft', 'draft')]) {
      await db
          .into(db.prescriptions)
          .insert(
            PrescriptionsCompanion.insert(
              id: id,
              practiceId: practiceId,
              patientId: 'p1',
              dentistId: offlineDentist,
              prescribedOn: at(0),
              status: Value(status),
              updatedAt: Value(at(10)),
            ),
          );
    }
    await db
        .into(db.documents)
        .insert(
          DocumentsCompanion.insert(
            id: 'xray',
            practiceId: practiceId,
            patientId: 'p1',
            kind: 'xray',
            title: 'Panoramique',
            mimeType: 'image/png',
            sizeBytes: 1,
            createdAt: Value(at(8)),
          ),
        );

    final activity = LocalActivityRepository(account.workspace);
    final all = await activity
        .watchLatest(practiceId, kinds: ActivityKind.values.toSet())
        .first;
    expect(all.map((a) => a.id), ['rx', 'kept', 'xray']);
    expect(all[1].amount, const Money(100000));
    expect(all[1].patientName, 'Amira Ben Salah');
    expect(all[2].document, DocumentKind.xray);

    final documents = await activity
        .watchLatest(practiceId, kinds: {ActivityKind.document})
        .first;
    expect(documents.map((a) => a.id), ['xray']);
    expect(
      await activity.watchLatest(practiceId, kinds: const {}).first,
      isEmpty,
    );
  });
}
