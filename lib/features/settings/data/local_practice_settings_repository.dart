import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/settings/domain/practice_settings.dart';
import 'package:drift/drift.dart';

class LocalPracticeSettingsRepository implements PracticeSettingsRepository {
  const LocalPracticeSettingsRepository(this._workspace);

  final AccountWorkspace _workspace;

  AppDatabase get _db => _workspace.services.database;

  SimpleSelectStatement<$PracticesTable, PracticeRow> _practice(String id) =>
      _db.select(_db.practices)..where((p) => p.id.equals(id));

  @override
  Stream<PracticeSettings?> watchPractice(String practiceId) =>
      _practice(practiceId).watchSingleOrNull().map(
        (row) => row == null
            ? null
            : PracticeSettings(
                name: row.name,
                phone: row.phone ?? '',
                taxId: row.taxId ?? '',
                address: row.address ?? '',
                region: row.region ?? '',
                hours: OpeningHours.fromJson(row.openingHours),
                appointmentMinutes: row.defaultAppointmentMinutes,
                stepMinutes: row.calendarStepMinutes,
                vatRateBp: row.vatRateBp,
                invoicePrefix: row.invoicePrefix,
                receiptPrefix: row.receiptPrefix,
                invoiceFooter: row.invoiceFooter ?? '',
              ),
      );

  static Value<String?> _optional(String text) =>
      Value(text.trim().isEmpty ? null : text.trim());

  @override
  Future<Result<void>> savePractice(
    String practiceId,
    PracticeSettings settings,
  ) => _guard(() async {
    final current = await _practice(practiceId).getSingle();
    await _workspace.services.store.update(
      _db.practices,
      practiceId,
      PracticesCompanion(
        name: Value(settings.name.trim()),
        phone: _optional(settings.phone),
        taxId: _optional(settings.taxId),
        address: _optional(settings.address),
        region: _optional(settings.region),
        // The server orders the days as it likes. The same hours written in
        // another order are no change.
        openingHours:
            settings.hours == OpeningHours.fromJson(current.openingHours)
            ? const Value.absent()
            : Value(settings.hours.toJson()),
        defaultAppointmentMinutes: Value(settings.appointmentMinutes),
        calendarStepMinutes: Value(settings.stepMinutes),
        vatRateBp: Value(settings.vatRateBp),
        invoicePrefix: Value(settings.invoicePrefix),
        receiptPrefix: Value(settings.receiptPrefix),
        invoiceFooter: _optional(settings.invoiceFooter),
      ),
    );
  });

  @override
  Stream<OwnProfile?> watchProfile(String practiceId) {
    final account = _workspace.services.accountId;
    final own = _db.select(
      _db.practiceMembers,
    )..where((m) => m.practiceId.equals(practiceId) & m.userId.equals(account));
    return own.watchSingleOrNull().map(
      (row) => row == null
          ? null
          : OwnProfile(
              memberId: row.id,
              name: row.displayName,
              isDentist: row.role == 'dentist',
              licenseNumber: row.licenseNumber ?? '',
              specialty: row.specialty ?? 'general',
            ),
    );
  }

  @override
  Future<Result<void>> saveProfile(OwnProfile profile) => _guard(
    () => _workspace.services.store.update(
      _db.practiceMembers,
      profile.memberId,
      PracticeMembersCompanion(
        displayName: Value(profile.name.trim()),
        licenseNumber: profile.isDentist
            ? _optional(profile.licenseNumber)
            : const Value.absent(),
        specialty: profile.isDentist
            ? Value(profile.specialty)
            : const Value.absent(),
      ),
    ),
  );

  static Future<Result<void>> _guard(Future<void> Function() write) async {
    try {
      await write();
      return const Ok(null);
    } on Object catch (error) {
      return Err(StorageFailure('$error'));
    }
  }
}
