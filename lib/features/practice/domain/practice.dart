import 'package:dentalflow/core/error/result.dart';
import 'package:equatable/equatable.dart';

enum PracticeRole { dentist, secretary, assistant }

/// What a role may see and change. The server applies the same rules: this only
/// decides what is shown.
enum Permission {
  agenda('agenda'),
  patients('patients'),
  odontogram('odontogram'),
  clinicalNotes('clinical_notes'),
  prescriptions('prescriptions'),
  billing('billing'),
  inventory('inventory'),
  financialReports('financial_reports'),
  teamSettings('team_settings');

  const Permission(this.code);

  /// Name on the server.
  final String code;
}

/// A practice the person belongs to.
class Membership extends Equatable {
  const Membership({
    required this.practiceId,
    required this.practiceName,
    required this.role,
    required this.isOwner,
    required this.displayName,
    this.region,
  });

  final String practiceId;
  final String practiceName;
  final String? region;
  final PracticeRole role;
  final bool isOwner;
  final String displayName;

  @override
  List<Object?> get props => [
    practiceId,
    practiceName,
    region,
    role,
    isOwner,
    displayName,
  ];
}

class Invitation extends Equatable {
  const Invitation({
    required this.id,
    required this.practiceName,
    required this.role,
  });

  final String id;
  final String practiceName;
  final PracticeRole role;

  @override
  List<Object?> get props => [id, practiceName, role];
}

enum PracticeType { individual, group, clinic }

/// What is asked to create a practice. [id] is chosen once per setup, so that
/// trying again after a lost answer does not create a second practice.
class PracticeDraft extends Equatable {
  const PracticeDraft({
    required this.id,
    this.name = '',
    this.type = PracticeType.individual,
    this.region = 'Tunis',
    this.displayName = '',
    this.licenseNumber = '',
    this.specialty = 'general',
    this.address = '',
    this.phone = '',
    this.taxId = '',
  });

  final String id;
  final String name;
  final PracticeType type;
  final String region;
  final String displayName;
  final String licenseNumber;
  final String specialty;
  final String address;
  final String phone;
  final String taxId;

  /// The hours of the design, which can be changed later in the settings.
  static const openingHours = <String, List<List<String>>>{
    'mon': _weekday,
    'tue': _weekday,
    'wed': _weekday,
    'thu': _weekday,
    'fri': _weekday,
    'sat': [
      ['08:30', '13:00'],
    ],
    'sun': [],
  };
  static const _weekday = [
    ['08:30', '17:30'],
  ];

  /// The 24 governorates. Names are proper nouns, the same in every language.
  static const regions = [
    'Ariana',
    'Béja',
    'Ben Arous',
    'Bizerte',
    'Gabès',
    'Gafsa',
    'Jendouba',
    'Kairouan',
    'Kasserine',
    'Kébili',
    'Le Kef',
    'Mahdia',
    'La Manouba',
    'Médenine',
    'Monastir',
    'Nabeul',
    'Sfax',
    'Sidi Bouzid',
    'Siliana',
    'Sousse',
    'Tataouine',
    'Tozeur',
    'Tunis',
    'Zaghouan',
  ];

  static const specialties = [
    'general',
    'orthodontics',
    'periodontics',
    'pediatric',
  ];

  PracticeDraft copyWith({
    String? name,
    PracticeType? type,
    String? region,
    String? displayName,
    String? licenseNumber,
    String? specialty,
    String? address,
    String? phone,
    String? taxId,
  }) => PracticeDraft(
    id: id,
    name: name ?? this.name,
    type: type ?? this.type,
    region: region ?? this.region,
    displayName: displayName ?? this.displayName,
    licenseNumber: licenseNumber ?? this.licenseNumber,
    specialty: specialty ?? this.specialty,
    address: address ?? this.address,
    phone: phone ?? this.phone,
    taxId: taxId ?? this.taxId,
  );

  @override
  List<Object?> get props => [
    id,
    name,
    type,
    region,
    displayName,
    licenseNumber,
    specialty,
    address,
    phone,
    taxId,
  ];
}

abstract interface class PracticeRepository {
  /// Practices known on this device, by name.
  Stream<List<Membership>> watchMemberships();

  /// What this member may do, as known on this device.
  Stream<Set<Permission>> watchPermissions(Membership membership);

  /// Asks the server which practices the person belongs to.
  Future<Result<List<Membership>>> refreshMemberships();

  Future<Result<List<Invitation>>> invitations();

  Future<Result<void>> accept(Invitation invitation, String displayName);

  Future<Result<void>> create(PracticeDraft draft);

  Future<Result<void>> invite(
    String practiceId,
    String email,
    PracticeRole role,
  );
}
