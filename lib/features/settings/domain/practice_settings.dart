import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:equatable/equatable.dart';

/// What the whole practice shares.
class PracticeSettings extends Equatable {
  const PracticeSettings({
    required this.name,
    required this.hours,
    this.phone = '',
    this.taxId = '',
    this.address = '',
    this.region = '',
    this.appointmentMinutes = 45,
    this.stepMinutes = 15,
    this.vatRateBp = 700,
    this.invoicePrefix = 'FAC',
    this.receiptPrefix = 'REC',
    this.invoiceFooter = '',
  });

  static const durations = [30, 45, 60];
  static const steps = [10, 15, 30];

  final String name;
  final String phone;
  final String taxId;
  final String address;
  final String region;
  final OpeningHours hours;
  final int appointmentMinutes;
  final int stepMinutes;

  /// In hundredths of a percent: 700 is 7 %.
  final int vatRateBp;
  final String invoicePrefix;
  final String receiptPrefix;
  final String invoiceFooter;

  PracticeSettings copyWith({
    String? name,
    String? phone,
    String? taxId,
    String? address,
    String? region,
    OpeningHours? hours,
    int? appointmentMinutes,
    int? stepMinutes,
    int? vatRateBp,
    String? invoicePrefix,
    String? receiptPrefix,
    String? invoiceFooter,
  }) => PracticeSettings(
    name: name ?? this.name,
    phone: phone ?? this.phone,
    taxId: taxId ?? this.taxId,
    address: address ?? this.address,
    region: region ?? this.region,
    hours: hours ?? this.hours,
    appointmentMinutes: appointmentMinutes ?? this.appointmentMinutes,
    stepMinutes: stepMinutes ?? this.stepMinutes,
    vatRateBp: vatRateBp ?? this.vatRateBp,
    invoicePrefix: invoicePrefix ?? this.invoicePrefix,
    receiptPrefix: receiptPrefix ?? this.receiptPrefix,
    invoiceFooter: invoiceFooter ?? this.invoiceFooter,
  );

  @override
  List<Object?> get props => [
    name,
    phone,
    taxId,
    address,
    region,
    hours,
    appointmentMinutes,
    stepMinutes,
    vatRateBp,
    invoicePrefix,
    receiptPrefix,
    invoiceFooter,
  ];
}

/// The person, as printed on prescriptions and receipts.
class OwnProfile extends Equatable {
  const OwnProfile({
    required this.memberId,
    required this.name,
    required this.isDentist,
    this.licenseNumber = '',
    this.specialty = 'general',
  });

  final String memberId;
  final String name;
  final bool isDentist;
  final String licenseNumber;
  final String specialty;

  OwnProfile copyWith({
    String? name,
    String? licenseNumber,
    String? specialty,
  }) => OwnProfile(
    memberId: memberId,
    name: name ?? this.name,
    isDentist: isDentist,
    licenseNumber: licenseNumber ?? this.licenseNumber,
    specialty: specialty ?? this.specialty,
  );

  @override
  List<Object?> get props => [
    memberId,
    name,
    isDentist,
    licenseNumber,
    specialty,
  ];
}

/// The rules of the server, checked before saving.
abstract final class PracticeRules {
  static final _prefix = RegExp(r'^[A-Z0-9]{1,8}$');
  static final _rate = RegExp(r'^(\d{1,3})(?:[.,](\d{1,2}))?$');

  static bool prefix(String text) => _prefix.hasMatch(text);

  /// "7" is 700 and "5,5" is 550. Null when it is not a rate up to 100 %.
  static int? parseRate(String text) {
    final match = _rate.firstMatch(text.trim());
    if (match == null) return null;
    final rate =
        int.parse(match[1]!) * 100 +
        int.parse((match[2] ?? '').padRight(2, '0'));
    return rate > 10000 ? null : rate;
  }
}

/// Works offline: changes are queued like the others.
abstract interface class PracticeSettingsRepository {
  Stream<PracticeSettings?> watchPractice(String practiceId);

  /// Sends only what changed.
  Future<Result<void>> savePractice(
    String practiceId,
    PracticeSettings settings,
  );

  Stream<OwnProfile?> watchProfile(String practiceId);

  Future<Result<void>> saveProfile(OwnProfile profile);
}
