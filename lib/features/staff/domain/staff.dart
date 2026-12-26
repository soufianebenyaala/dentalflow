import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:equatable/equatable.dart';

/// Someone who belongs to the practice.
class Member extends Equatable {
  const Member({
    required this.id,
    required this.userId,
    required this.name,
    required this.role,
    this.isOwner = false,
    this.isActive = true,
    this.isSelf = false,
  });

  final String id;
  final String userId;
  final String name;
  final PracticeRole role;
  final bool isOwner;

  /// False once suspended: the person no longer sees the practice.
  final bool isActive;

  /// The person who is looking.
  final bool isSelf;

  /// The owner keeps everything, and nobody changes their own access. The
  /// server refuses both as well.
  bool get canChange => !isOwner && !isSelf;

  @override
  List<Object?> get props => [
    id,
    userId,
    name,
    role,
    isOwner,
    isActive,
    isSelf,
  ];
}

/// An invitation that nobody has accepted yet.
class SentInvitation extends Equatable {
  const SentInvitation({
    required this.id,
    required this.email,
    required this.role,
    required this.expiresAt,
    this.isExpired = false,
  });

  final String id;
  final String email;
  final PracticeRole role;

  /// In the time of the practice.
  final DateTime expiresAt;
  final bool isExpired;

  @override
  List<Object?> get props => [id, email, role, expiresAt, isExpired];
}

/// What each role may do.
typedef RoleAccess = Map<PracticeRole, Set<Permission>>;

/// What the team works on, as far as the log says it. Details, such as the
/// lines of an invoice, are part of the thing they belong to.
enum TeamSubject {
  appointment('appointments'),
  patient('patients'),
  document('documents'),
  consultation('consultations'),
  tooth('tooth_findings'),
  plan('treatment_plans'),
  prescription('prescriptions'),
  invoice('invoices'),
  payment('payments'),
  product('inventory_items'),
  stock('inventory_movements'),
  service('services'),
  member('practice_members'),
  permission('role_permissions'),
  practice('practices');

  const TeamSubject(this.table);

  /// Name on the server.
  final String table;
}

enum TeamAction { created, moved, changed, removed }

/// Something a member did. The log holds neither names nor values.
class TeamActivity extends Equatable {
  const TeamActivity({
    required this.memberId,
    required this.subject,
    required this.action,
    required this.at,
  });

  /// The account of the member. Null for the server itself.
  final String? memberId;
  final TeamSubject subject;
  final TeamAction action;

  /// In the time of the practice.
  final DateTime at;

  bool _sameAs(TeamActivity other) =>
      memberId == other.memberId &&
      subject == other.subject &&
      action == other.action;

  /// The latest [limit], where the same thing done several times in a row
  /// counts once: saving permissions changes many lines.
  static List<TeamActivity> latest(List<TeamActivity> all, {int limit = 6}) {
    final kept = <TeamActivity>[];
    for (final entry in all) {
      if (kept.isNotEmpty && kept.last._sameAs(entry)) continue;
      if (kept.length == limit) break;
      kept.add(entry);
    }
    return kept;
  }

  @override
  List<Object?> get props => [memberId, subject, action, at];
}

/// What the server alone knows about the team.
class TeamOnline extends Equatable {
  const TeamOnline({
    required this.today,
    this.invitations = const [],
    this.activity = const [],
    this.lastSeen = const {},
  });

  /// In the time of the practice.
  final DateTime today;
  final List<SentInvitation> invitations;
  final List<TeamActivity> activity;

  /// Last change made by each account, in the time of the practice.
  final Map<String, DateTime> lastSeen;

  @override
  List<Object?> get props => [today, invitations, activity, lastSeen];
}
