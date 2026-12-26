import 'dart:async';

import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/staff/domain/staff.dart';
import 'package:dentalflow/features/staff/domain/staff_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class StaffState extends Equatable {
  const StaffState({
    this.members,
    this.online,
    this.failure,
    this.isReading = false,
    this.isBusy = false,
  });

  /// Null until read.
  final List<Member>? members;

  /// Null until the server answered once.
  final TeamOnline? online;

  /// Why the server did not answer last time.
  final Failure? failure;
  final bool isReading;

  /// An invitation or a change of access is on its way.
  final bool isBusy;

  String? nameOf(String? accountId) =>
      members?.where((member) => member.userId == accountId).firstOrNull?.name;

  @override
  List<Object?> get props => [members, online, failure, isReading, isBusy];
}

class StaffCubit extends Cubit<StaffState> {
  StaffCubit(this._staff, this._practices, {required this._practiceId})
    : super(const StaffState()) {
    _members = _staff
        .watchMembers(_practiceId)
        .listen((members) => _set(members: members));
    unawaited(refresh());
  }

  final StaffRepository _staff;
  final PracticeRepository _practices;
  final String _practiceId;
  late final StreamSubscription<List<Member>> _members;

  void _set({List<Member>? members, bool? isReading, bool? isBusy}) {
    if (isClosed) return;
    emit(
      StaffState(
        members: members ?? state.members,
        online: state.online,
        failure: state.failure,
        isReading: isReading ?? state.isReading,
        isBusy: isBusy ?? state.isBusy,
      ),
    );
  }

  Future<void> refresh() async {
    _set(isReading: true);
    final answer = await _staff.readOnline(_practiceId);
    if (isClosed) return;
    emit(
      StaffState(
        members: state.members,
        online: switch (answer) {
          Ok(:final value) => value,
          Err() => state.online,
        },
        failure: switch (answer) {
          Ok() => null,
          Err(:final failure) => failure,
        },
        isBusy: state.isBusy,
      ),
    );
  }

  /// Each returns what went wrong, or null.
  Future<Failure?> invite(String email, PracticeRole role) =>
      _run(() => _practices.invite(_practiceId, email, role));

  Future<Failure?> revoke(SentInvitation invitation) =>
      _run(() => _staff.revoke(invitation));

  Future<Failure?> changeAccess(
    Member member, {
    PracticeRole? role,
    bool? isActive,
  }) => _run(
    () => _staff.changeAccess(
      member,
      role: role ?? member.role,
      isActive: isActive ?? member.isActive,
    ),
  );

  Future<Failure?> _run(Future<Result<void>> Function() action) async {
    _set(isBusy: true);
    final answer = await action();
    _set(isBusy: false);
    if (answer case Err(:final failure)) return failure;
    if (!isClosed) await refresh();
    return null;
  }

  @override
  Future<void> close() {
    unawaited(_members.cancel());
    return super.close();
  }
}
