import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/staff/domain/staff.dart';

abstract interface class StaffRepository {
  /// Works offline. The owner first, then by name.
  Stream<List<Member>> watchMembers(String practiceId);

  /// Works offline.
  Stream<RoleAccess> watchAccess(String practiceId);

  /// Works offline: sent with the next synchronization. The server applies it
  /// at once to everyone.
  Future<Result<void>> saveAccess(
    String practiceId,
    Map<(PracticeRole, Permission), bool> changes,
  );

  /// Needs the network.
  Future<Result<TeamOnline>> readOnline(String practiceId);

  /// Needs the network.
  Future<Result<void>> revoke(SentInvitation invitation);

  /// Needs the network, so that a suspended person really loses access when the
  /// page says so.
  Future<Result<void>> changeAccess(
    Member member, {
    required PracticeRole role,
    required bool isActive,
  });
}
