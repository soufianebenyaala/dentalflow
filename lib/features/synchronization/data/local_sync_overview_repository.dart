import 'dart:convert';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/tables/sync.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/sync/row_codec.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/utils/practice_time.dart';
import 'package:dentalflow/features/synchronization/domain/sync_overview.dart';
import 'package:drift/drift.dart';

/// How a table is presented: what it is, and where its name comes from.
class _Source {
  const _Source(this.subject, {this.name, this.parent, this.via});

  final SyncSubject subject;

  /// The column with its own name.
  final String? name;

  /// Otherwise the name is the one of this table, reached by [via].
  final String? parent;
  final String? via;
}

const _ofPatient = (parent: 'patients', via: 'patient_id');

final _sources = <String, _Source>{
  'patients': const _Source(SyncSubject.patient, name: 'full_name'),
  for (final (table, subject) in const [
    ('appointments', SyncSubject.appointment),
    ('consultations', SyncSubject.consultation),
    ('tooth_findings', SyncSubject.tooth),
    ('tooth_notes', SyncSubject.tooth),
    ('treatment_plans', SyncSubject.plan),
    ('prescriptions', SyncSubject.prescription),
    ('documents', SyncSubject.document),
    ('invoices', SyncSubject.invoice),
  ])
    table: _Source(subject, parent: _ofPatient.parent, via: _ofPatient.via),
  'payments': const _Source(
    SyncSubject.payment,
    parent: 'invoices',
    via: 'invoice_id',
  ),
  'services': const _Source(SyncSubject.service, name: 'name'),
  'medications': const _Source(SyncSubject.medication, name: 'name'),
  'suppliers': const _Source(SyncSubject.supplier, name: 'name'),
  'inventory_items': const _Source(SyncSubject.product, name: 'name'),
  'inventory_movements': const _Source(
    SyncSubject.stock,
    parent: 'inventory_items',
    via: 'item_id',
  ),
  'practices': const _Source(SyncSubject.practice, name: 'name'),
  'practice_members': const _Source(SyncSubject.member, name: 'display_name'),
  'role_permissions': const _Source(SyncSubject.permission),
};

/// Records shown as a part of another one.
const _parts = <String, ({String owner, String via})>{
  'patient_alerts': (owner: 'patients', via: 'patient_id'),
  'treatment_items': (owner: 'treatment_plans', via: 'plan_id'),
  'prescription_items': (owner: 'prescriptions', via: 'prescription_id'),
  'invoice_items': (owner: 'invoices', via: 'invoice_id'),
};

/// Columns that point to a record with a name.
const _references = <String, String>{
  'patient_id': 'patients',
  'dentist_id': 'practice_members',
  'service_id': 'services',
  'supplier_id': 'suppliers',
  'medication_id': 'medications',
};

const _codes = {
  'status',
  'sex',
  'coverage',
  'specialty',
  'practice_type',
  'cancel_reason',
};

class LocalSyncOverviewRepository implements SyncOverviewRepository {
  const LocalSyncOverviewRepository(this._workspace);

  static const _shown = 50;

  final AccountWorkspace _workspace;

  @override
  Stream<SyncOverview> watch() {
    final db = _workspace.services.database;
    return db
        .customSelect(
          'SELECT 1',
          readsFrom: {db.syncQueue, db.syncShadows, db.documentFiles},
        )
        .watch()
        .asyncMap((_) => _Reader(_workspace.services).read());
  }

  Future<QueueEntry> _entry(int seq) {
    final db = _workspace.services.database;
    return (db.select(
      db.syncQueue,
    )..where((q) => q.seq.equals(seq))).getSingle();
  }

  @override
  Future<Result<void>> solve(SyncConflict conflict, {required bool keepMine}) =>
      _guard(() async {
        final entry = await _entry(conflict.seq);
        await _workspace.services.store.resolveConflict(
          entry,
          keepMine ? _fieldsOf(entry).toSet() : const {},
        );
      });

  @override
  Future<Result<void>> retry(SyncRefusal refusal) => _guard(
    () async => _workspace.services.store.retry(await _entry(refusal.seq)),
  );

  @override
  Future<Result<void>> discard(SyncRefusal refusal) => _guard(
    () async => _workspace.services.store.discard(await _entry(refusal.seq)),
  );

  static Future<Result<void>> _guard(Future<void> Function() action) async {
    try {
      await action();
      return const Ok(null);
    } on Object catch (error) {
      return Err(StorageFailure('$error'));
    }
  }
}

List<String> _fieldsOf(QueueEntry entry) =>
    (jsonDecode(entry.conflictFields ?? '[]') as List<Object?>).cast<String>();

/// One reading of the queue. It remembers the records it already looked up.
class _Reader {
  _Reader(this._services) : _codec = RowCodec(_services.database);

  final AccountServices _services;
  final RowCodec _codec;
  final _rows = <(String, String), Map<String, Object?>?>{};
  final _times = <String, PracticeTime>{};

  AppDatabase get _db => _services.database;

  Future<SyncOverview> read() async {
    final entries = await (_db.select(
      _db.syncQueue,
    )..orderBy([(q) => OrderingTerm.asc(q.seq)])).get();
    final items = <(String, String), SyncItem>{};
    final conflicts = <SyncConflict>[];
    final refusals = <SyncRefusal>[];
    for (final entry in entries) {
      final (table, id) = await _owner(entry.entityTable, entry.entityId);
      final subject = _sources[table]!.subject;
      final at = await _wall(
        entry.practiceId,
        DateTime.fromMicrosecondsSinceEpoch(entry.createdAt, isUtc: true),
      );
      final action = _actionOf(entry);
      final known = items[(table, id)];
      final state = switch (entry.status) {
        QueueStatus.conflict => SyncItemState.conflict,
        QueueStatus.rejected => SyncItemState.refused,
        QueueStatus.pending => SyncItemState.waiting,
      };
      // Naming a record costs a few readings: only those that are shown.
      final detail =
          known?.detail ??
          (items.length < LocalSyncOverviewRepository._shown ||
                  state != SyncItemState.waiting
              ? await _name(table, id)
              : '');
      items[(table, id)] = SyncItem(
        id: id,
        subject: subject,
        // Changing a part of a record changes the record.
        action: table == entry.entityTable
            ? (known?.action == SyncAction.created
                  ? SyncAction.created
                  : action)
            : known?.action ?? SyncAction.changed,
        state: known != null && known.state.index < state.index
            ? known.state
            : state,
        at: at,
        detail: detail,
      );
      if (state == SyncItemState.conflict) {
        conflicts.add(await _conflict(entry, subject, detail, at));
      } else if (state == SyncItemState.refused) {
        refusals.add(
          SyncRefusal(
            seq: entry.seq,
            subject: subject,
            action: action,
            reason: _reasonOf(entry.errorCode),
            at: at,
            detail: detail,
          ),
        );
      }
    }
    await _addFiles(items);
    final all = items.values.toList()
      ..sort((a, b) {
        final byState = a.state.index.compareTo(b.state.index);
        return byState != 0 ? byState : b.at.compareTo(a.at);
      });
    final named = [
      for (final item in all)
        if (item.detail.isNotEmpty || item.subject == SyncSubject.permission)
          item,
    ].take(LocalSyncOverviewRepository._shown).toList();
    return SyncOverview(
      items: named,
      more: all.length - named.length,
      conflicts: conflicts,
      refusals: refusals,
    );
  }

  /// Files travel after their record.
  Future<void> _addFiles(Map<(String, String), SyncItem> items) async {
    final waiting = await _db
        .customSelect(
          'SELECT d.id, d.practice_id, d.created_at FROM document_files f '
          'JOIN documents d ON d.id = f.document_id WHERE NOT f.is_sent',
        )
        .get();
    for (final row in waiting) {
      final id = row.read<String>('id');
      if (items.containsKey(('documents', id))) continue;
      items[('documents', id)] = SyncItem(
        id: id,
        subject: SyncSubject.document,
        action: SyncAction.created,
        state: SyncItemState.waiting,
        at: await _wall(
          row.read<String>('practice_id'),
          DateTime.fromMicrosecondsSinceEpoch(
            row.read<int>('created_at'),
            isUtc: true,
          ),
        ),
        detail: await _name('documents', id),
      );
    }
  }

  Future<SyncConflict> _conflict(
    QueueEntry entry,
    SyncSubject subject,
    String detail,
    DateTime at,
  ) async {
    final (table, id) = (entry.entityTable, entry.entityId);
    final mine = _codec.toLocal(table, jsonDecode(entry.patch) as ServerRow);
    final server = await _services.store.serverVersion(table, id) ?? const {};
    final theirs = _codec.toLocal(table, server);
    final time = await _time(entry.practiceId);
    Future<Object?> value(String name, FieldKind kind, Object? stored) async {
      if (name == 'deleted_at') return stored != null;
      if (stored == null) return null;
      return switch (kind) {
        FieldKind.instant => time.toWall(
          DateTime.fromMicrosecondsSinceEpoch(stored as int, isUtc: true),
        ),
        FieldKind.day => DateTime.parse('${stored}T00:00:00Z'),
        FieldKind.money => Money(stored as int),
        FieldKind.yesNo => stored == 1,
        FieldKind.hours => jsonDecode(stored as String),
        FieldKind.minutes || FieldKind.rate => stored,
        FieldKind.code => '$stored',
        FieldKind.text => switch (_references[name]) {
          null when '$stored'.startsWith('[') =>
            (jsonDecode('$stored') as List<Object?>).join(', '),
          null => '$stored',
          final target => await _name(target, '$stored'),
        },
      };
    }

    final author = server['updated_by'];
    final members = author == null
        ? null
        : await (_db.select(_db.practiceMembers)..where(
                (m) =>
                    m.practiceId.equals(entry.practiceId) &
                    m.userId.equals('$author'),
              ))
              .getSingleOrNull();
    return SyncConflict(
      seq: entry.seq,
      subject: subject,
      detail: detail,
      mineAt: at,
      otherName: members?.displayName,
      otherAt: switch (theirs['updated_at']) {
        final int stored => time.toWall(
          DateTime.fromMicrosecondsSinceEpoch(stored, isUtc: true),
        ),
        _ => null,
      },
      fields: [
        for (final name in _fieldsOf(entry))
          ConflictField(
            name: name,
            kind: _kindOf(table, name),
            mine: await value(name, _kindOf(table, name), mine[name]),
            theirs: await value(name, _kindOf(table, name), theirs[name]),
          ),
      ],
    );
  }

  FieldKind _kindOf(String table, String name) {
    final column = _codec.table(table).columnsByName[name];
    return switch (name) {
      'deleted_at' => FieldKind.yesNo,
      'opening_hours' => FieldKind.hours,
      'vat_rate_bp' => FieldKind.rate,
      'birth_date' || 'invoice_date' => FieldKind.day,
      _ when _codes.contains(name) => FieldKind.code,
      _ when name.endsWith('_millimes') => FieldKind.money,
      _ when name.endsWith('_minutes') => FieldKind.minutes,
      _ when name.endsWith('_at') => FieldKind.instant,
      _ when name.endsWith('_on') => FieldKind.day,
      _ when column?.type == DriftSqlType.bool => FieldKind.yesNo,
      _ => FieldKind.text,
    };
  }

  static SyncAction _actionOf(QueueEntry entry) {
    if (entry.isInsert) return SyncAction.created;
    final patch = jsonDecode(entry.patch) as ServerRow;
    return patch['deleted_at'] != null
        ? SyncAction.removed
        : SyncAction.changed;
  }

  static RefusalReason _reasonOf(String? code) => switch (code) {
    '42501' => RefusalReason.permission,
    'DF002' => RefusalReason.locked,
    'DF004' || 'DF005' => RefusalReason.billing,
    _ => RefusalReason.invalid,
  };

  Future<Map<String, Object?>?> _row(String table, String id) async =>
      _rows[(table, id)] ??= await _codec.read(table, id);

  Future<(String, String)> _owner(String table, String id) async {
    final part = _parts[table];
    if (part == null) return (table, id);
    final owner = (await _row(table, id))?[part.via];
    return (part.owner, owner as String? ?? id);
  }

  /// Empty when the record is no longer on this device.
  Future<String> _name(String table, String id) async {
    final source = _sources[table]!;
    final row = await _row(table, id);
    if (row == null) return '';
    if (source.name case final column?) return row[column] as String? ?? '';
    return switch ((source.parent, row[source.via])) {
      (final parent?, final String target) => _name(parent, target),
      _ => '',
    };
  }

  Future<DateTime> _wall(String practiceId, DateTime at) async =>
      (await _time(practiceId)).toWall(at);

  Future<PracticeTime> _time(String practiceId) async =>
      _times[practiceId] ??= PracticeTime(
        (await _row('practices', practiceId))?['timezone'] as String? ??
            PracticeTime.defaultZone,
      );
}
