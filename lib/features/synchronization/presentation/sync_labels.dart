import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/sync/sync_status.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/presentation/appointment_labels.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/practice/presentation/practice_labels.dart';
import 'package:dentalflow/features/synchronization/domain/sync_overview.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:dentalflow/features/treatments/presentation/treatment_labels.dart';
import 'package:intl/intl.dart' show DateFormat;

typedef SyncMessage = ({String title, String body, DfIcons icon, DfTone tone});

extension SyncLabels on AppLocalizations {
  String syncSubject(SyncSubject subject) => switch (subject) {
    SyncSubject.patient => syncOfPatient,
    SyncSubject.appointment => syncOfAppointment,
    SyncSubject.consultation => syncOfConsultation,
    SyncSubject.tooth => syncOfTooth,
    SyncSubject.plan => syncOfPlan,
    SyncSubject.prescription => syncOfPrescription,
    SyncSubject.document => syncOfDocument,
    SyncSubject.invoice => syncOfInvoice,
    SyncSubject.payment => syncOfPayment,
    SyncSubject.service => syncOfService,
    SyncSubject.medication => syncOfMedication,
    SyncSubject.product => syncOfProduct,
    SyncSubject.supplier => syncOfSupplier,
    SyncSubject.stock => syncOfStock,
    SyncSubject.practice => syncOfPractice,
    SyncSubject.member => syncOfMember,
    SyncSubject.permission => syncOfPermission,
  };

  /// "Rendez-vous, Amira Ben Salah".
  String syncRecord(SyncSubject subject, String detail) => detail.isEmpty
      ? syncSubject(subject)
      : '${syncSubject(subject)}$listSeparator${isolate(detail)}';

  String syncMoment(DateTime at, DateTime today) {
    final time = isolateLtr(DateFormat('HH:mm').format(at));
    return Dates.isSameDay(at, today)
        ? syncToday(time)
        : syncOnDay(Dates.dayMonth(at, localeName), time);
  }

  String syncAction(SyncAction action, String when) => switch (action) {
    SyncAction.created => syncCreatedAt(when),
    SyncAction.changed => syncChangedAt(when),
    SyncAction.removed => syncRemovedAt(when),
  };

  String syncItemState(SyncItemState state) => switch (state) {
    SyncItemState.waiting => syncStateWaiting,
    SyncItemState.conflict => syncStateConflict,
    SyncItemState.refused => syncStateRefused,
  };

  String syncRefusal(RefusalReason reason) => switch (reason) {
    RefusalReason.permission => syncRefusedPermission,
    RefusalReason.locked => syncRefusedLocked,
    RefusalReason.billing => syncRefusedBilling,
    RefusalReason.invalid => syncRefusedInvalid,
  };

  /// What the state means, and what to do about it.
  SyncMessage syncMessage(SyncStatus status, DateTime today) {
    final last = status.lastSuccess?.toLocal();
    return switch (status.display) {
      SyncDisplay.conflict => (
        title: syncConflictsTitle(status.queue.conflicts),
        body: syncChooseBody,
        icon: DfIcons.warning,
        tone: DfTone.attention,
      ),
      SyncDisplay.retry when status.sessionExpired => (
        title: sessionExpiredTitle,
        body: syncSessionBody,
        icon: DfIcons.lock,
        tone: DfTone.alert,
      ),
      SyncDisplay.retry when status.queue.rejected > 0 => (
        title: syncRetryTitle(status.queue.rejected),
        body: syncRetryBody,
        icon: DfIcons.warning,
        tone: DfTone.alert,
      ),
      SyncDisplay.retry => (
        title: syncFailingTitle,
        body: syncFailingBody,
        icon: DfIcons.warning,
        tone: DfTone.alert,
      ),
      SyncDisplay.offline => (
        title: syncOfflineTitle,
        body: syncOfflineBody,
        icon: DfIcons.cloudOff,
        tone: DfTone.neutral,
      ),
      SyncDisplay.running => (
        title: syncRunningTitle,
        body: syncOfflineTitle,
        icon: DfIcons.sync,
        tone: DfTone.active,
      ),
      SyncDisplay.waiting when status.queue.pending == 0 => (
        title: syncNeverTitle,
        body: syncNeverBody,
        icon: DfIcons.clock,
        tone: DfTone.attention,
      ),
      SyncDisplay.waiting => (
        title: syncWaitingTitle(status.queue.pending),
        body: syncWaitingBody,
        icon: DfIcons.clock,
        tone: DfTone.attention,
      ),
      SyncDisplay.upToDate => (
        title: syncDoneTitle,
        body: last == null ? '' : syncLastAt(syncMoment(last, today)),
        icon: DfIcons.cloud,
        tone: DfTone.positive,
      ),
    };
  }

  String syncField(String name) => switch (name) {
    'deleted_at' => fieldDeleted,
    'full_name' || 'name' || 'display_name' => fieldFullName,
    'birth_date' => fieldBirthDate,
    'sex' => fieldSex,
    'phone' => fieldPhone,
    'email' => fieldEmail,
    'address' => fieldAddress,
    'coverage' => fieldCoverage,
    'coverage_number' => fieldCoverageNumber,
    'notes' || 'note' || 'body' || 'details' || 'caption' => fieldNotes,
    'no_known_allergies' => fieldNoAllergies,
    'status' => fieldStatus,
    'starts_at' => fieldStart,
    'duration_minutes' => fieldDuration,
    'reason' || 'cancel_reason' => fieldReason,
    'dentist_id' => fieldDentist,
    'service_id' => fieldService,
    'tooth' => fieldTooth,
    'room' => fieldRoom,
    'category' => fieldCategory,
    'price_millimes' ||
    'purchase_price_millimes' ||
    'unit_price_millimes' => fieldPrice,
    'label' || 'title' => fieldLabel,
    'taken_on' || 'prescribed_on' || 'invoice_date' => fieldDate,
    'symptoms' => fieldSymptoms,
    'examination' => fieldExamination,
    'diagnosis' => fieldDiagnosis,
    'procedures' => fieldProcedures,
    'next_visit' => fieldNextVisit,
    'instructions' => fieldInstructions,
    'dose' || 'default_dose' => fieldDose,
    'frequency' => fieldFrequency,
    'quantity' => fieldQuantity,
    'alert_threshold' => fieldThreshold,
    'supplier_id' => fieldSupplier,
    'is_active' => fieldActive,
    'allowed' => fieldAllowed,
    'position' => fieldOrder,
    'region' => region,
    'tax_id' => taxId,
    'vat_rate_bp' => settingsVat,
    'invoice_prefix' => settingsInvoicePrefix,
    'receipt_prefix' => settingsReceiptPrefix,
    'invoice_footer' => settingsFooter,
    'default_appointment_minutes' => settingsDuration,
    'calendar_step_minutes' => settingsStep,
    'opening_hours' => settingsHours,
    'license_number' => licenseNumber,
    'specialty' => specialty,
    _ => fieldOther,
  };

  String syncValue(SyncSubject subject, ConflictField field, Object? value) =>
      switch ((field.kind, value)) {
        (_, null || '') => syncEmptyValue,
        (FieldKind.yesNo, final bool yes) => yes ? syncYes : syncNo,
        (FieldKind.money, final Money amount) => amount.format(localeName),
        (FieldKind.day, final DateTime day) => Dates.long(day, localeName),
        (FieldKind.instant, final DateTime at) =>
          '${Dates.long(at, localeName)}$listSeparator'
              '${isolateLtr(DateFormat('HH:mm').format(at))}',
        (FieldKind.minutes, final int minutes) => settingsMinutes(minutes),
        (FieldKind.rate, final int rate) => isolateLtr('${rate / 100} %'),
        (FieldKind.hours, final Map<String, Object?> hours) => _hours(hours),
        (FieldKind.code, final String code) => _code(subject, field.name, code),
        _ => isolate('$value'),
      };

  String _hours(Map<String, Object?> json) {
    final hours = OpeningHours.fromJson(json);
    final monday = DateTime.utc(2027, 1, 4);
    return [
      for (var day = 1; day <= 7; day++)
        [
          Dates.weekdayShort(monday.add(Duration(days: day - 1)), localeName),
          if (hours.onWeekday(day).isEmpty) closed,
          for (final period in hours.onWeekday(day))
            isolateLtr(
              '${OpeningHours.formatMinute(period.start)}-'
              '${OpeningHours.formatMinute(period.end)}',
            ),
        ].join(' '),
    ].join('\n');
  }

  String _code(SyncSubject subject, String field, String code) => switch ((
    field,
    subject,
  )) {
    ('status', SyncSubject.appointment) => _named(
      AppointmentStatus.values,
      (status) => status.code == code,
      appointmentStatus,
      code,
    ),
    ('status', SyncSubject.plan) => _named(
      ItemStatus.values,
      (status) => status.code == code,
      itemStatusName,
      code,
    ),
    ('status', _) when code == 'draft' => draft,
    ('status', _) when code == 'finalized' => finalized,
    ('sex', _) => _named(Sex.values, (sex) => sex.name == code, sexName, code),
    ('coverage', _) => _named(
      Coverage.values,
      (coverage) => coverage.name == code,
      coverageName,
      code,
    ),
    ('specialty', _) => specialtyName(code),
    _ => code,
  };

  static String _named<T>(
    List<T> values,
    bool Function(T value) test,
    String Function(T value) label,
    String code,
  ) => switch (values.where(test).firstOrNull) {
    null => code,
    final value => label(value),
  };
}

extension SyncSubjectLook on SyncSubject {
  DfIcons get icon => switch (this) {
    SyncSubject.patient => DfIcons.patients,
    SyncSubject.appointment => DfIcons.calendar,
    SyncSubject.consultation => DfIcons.stethoscope,
    SyncSubject.tooth => DfIcons.tooth,
    SyncSubject.plan || SyncSubject.service => DfIcons.star,
    SyncSubject.prescription => DfIcons.prescription,
    SyncSubject.medication => DfIcons.pill,
    SyncSubject.document => DfIcons.image,
    SyncSubject.invoice => DfIcons.document,
    SyncSubject.payment => DfIcons.card,
    SyncSubject.product ||
    SyncSubject.supplier ||
    SyncSubject.stock => DfIcons.box,
    SyncSubject.practice => DfIcons.home,
    SyncSubject.member => DfIcons.person,
    SyncSubject.permission => DfIcons.lock,
  };
}

extension SyncItemStateLook on SyncItemState {
  (DfIcons, DfTone) get look => switch (this) {
    SyncItemState.waiting => (DfIcons.clock, DfTone.attention),
    SyncItemState.conflict => (DfIcons.warning, DfTone.alert),
    SyncItemState.refused => (DfIcons.close, DfTone.alert),
  };
}
