import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/staff/domain/staff.dart';
import 'package:dentalflow/features/staff/domain/staff_repository.dart';

/// The team of the design, on Monday 11 January 2027.
const designTeam = [
  Member(
    id: 'm1',
    userId: 'account-1',
    name: 'Dr Leïla Mansouri',
    role: PracticeRole.dentist,
    isOwner: true,
    isSelf: true,
  ),
  Member(
    id: 'm2',
    userId: 'account-2',
    name: 'Dr Sami Rezgui',
    role: PracticeRole.dentist,
  ),
  Member(
    id: 'm3',
    userId: 'account-3',
    name: 'Ines Gharbi',
    role: PracticeRole.secretary,
  ),
];

final designTeamOnline = TeamOnline(
  today: DateTime.utc(2027, 1, 11, 10),
  invitations: [
    SentInvitation(
      id: 'i1',
      email: 'karim.jelassi@example.tn',
      role: PracticeRole.assistant,
      expiresAt: DateTime.utc(2027, 1, 20),
    ),
  ],
  activity: [
    TeamActivity(
      memberId: 'account-3',
      subject: TeamSubject.appointment,
      action: TeamAction.moved,
      at: DateTime.utc(2027, 1, 11, 9, 12),
    ),
    TeamActivity(
      memberId: 'account-3',
      subject: TeamSubject.invoice,
      action: TeamAction.created,
      at: DateTime.utc(2027, 1, 8, 17, 5),
    ),
    TeamActivity(
      memberId: 'account-1',
      subject: TeamSubject.permission,
      action: TeamAction.changed,
      at: DateTime.utc(2027, 1, 8, 16, 20),
    ),
  ],
  lastSeen: {
    for (final member in designTeam)
      member.userId: DateTime.utc(2027, 1, 11, 9),
  },
);

class FakeStaff implements StaffRepository {
  FakeStaff({this._members = const [], this.online});

  List<Member> _members;
  Result<TeamOnline>? online;
  Result<void> answer = const Ok(null);
  final revoked = <String>[];
  final changed = <(String, PracticeRole, bool)>[];
  RoleAccess access = {
    PracticeRole.dentist: Permission.values.toSet(),
    PracticeRole.secretary: {
      Permission.agenda,
      Permission.patients,
      Permission.billing,
      Permission.inventory,
    },
    PracticeRole.assistant: {
      Permission.agenda,
      Permission.patients,
      Permission.inventory,
    },
  };
  final _changes = StreamController<void>.broadcast();

  Stream<T> _watch<T>(T Function() read) => Stream.multi((listener) {
    listener.add(read());
    final changes = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = () async => unawaited(changes.cancel());
  });

  @override
  Stream<List<Member>> watchMembers(String practiceId) =>
      _watch(() => _members);

  @override
  Stream<RoleAccess> watchAccess(String practiceId) => _watch(() => access);

  @override
  Future<Result<void>> saveAccess(
    String practiceId,
    Map<(PracticeRole, Permission), bool> changes,
  ) async {
    if (answer is Err) return answer;
    access = {
      for (final role in PracticeRole.values)
        role: {
          for (final permission in Permission.values)
            if (changes[(role, permission)] ??
                access[role]!.contains(permission))
              permission,
        },
    };
    _changes.add(null);
    return answer;
  }

  @override
  Future<Result<TeamOnline>> readOnline(String practiceId) async =>
      online ?? Ok(designTeamOnline);

  @override
  Future<Result<void>> revoke(SentInvitation invitation) async {
    if (answer is Ok) revoked.add(invitation.id);
    return answer;
  }

  @override
  Future<Result<void>> changeAccess(
    Member member, {
    required PracticeRole role,
    required bool isActive,
  }) async {
    if (answer is Err) return answer;
    changed.add((member.id, role, isActive));
    _members = [
      for (final other in _members)
        other.id == member.id
            ? Member(
                id: other.id,
                userId: other.userId,
                name: other.name,
                role: role,
                isActive: isActive,
              )
            : other,
    ];
    _changes.add(null);
    return answer;
  }
}
