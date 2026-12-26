import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/staff/domain/staff.dart';
import 'package:dentalflow/features/staff/domain/staff_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class PermissionsState extends Equatable {
  const PermissionsState({
    this.saved,
    this.changes = const {},
    this.role = PracticeRole.secretary,
    this.isBusy = false,
  });

  /// Null until read.
  final RoleAccess? saved;

  /// What was pressed and not saved yet.
  final Map<(PracticeRole, Permission), bool> changes;

  /// The role on screen, on a phone.
  final PracticeRole role;
  final bool isBusy;

  bool allows(PracticeRole role, Permission permission) =>
      changes[(role, permission)] ??
      saved?[role]?.contains(permission) ??
      false;

  @override
  List<Object?> get props => [saved, changes, role, isBusy];
}

class PermissionsCubit extends Cubit<PermissionsState> {
  PermissionsCubit(this._staff, {required this._practiceId})
    : super(const PermissionsState()) {
    _access = _staff
        .watchAccess(_practiceId)
        .listen((saved) => _emit(saved: saved));
  }

  /// Dentists keep full access, as in the design.
  static const editable = [PracticeRole.secretary, PracticeRole.assistant];

  final StaffRepository _staff;
  final String _practiceId;
  late final StreamSubscription<RoleAccess> _access;

  void _emit({
    RoleAccess? saved,
    Map<(PracticeRole, Permission), bool>? changes,
    PracticeRole? role,
    bool? isBusy,
  }) {
    final access = saved ?? state.saved;
    emit(
      PermissionsState(
        saved: access,
        // Pressing twice, or the same change made elsewhere, is no change.
        changes: {
          for (final MapEntry(key: (role, permission), :value)
              in (changes ?? state.changes).entries)
            if ((access?[role]?.contains(permission) ?? false) != value)
              (role, permission): value,
        },
        role: role ?? state.role,
        isBusy: isBusy ?? state.isBusy,
      ),
    );
  }

  void show(PracticeRole role) => _emit(role: role);

  void allow(PracticeRole role, Permission permission, {required bool value}) {
    if (!editable.contains(role)) return;
    _emit(changes: {...state.changes, (role, permission): value});
  }

  Future<bool> save() async {
    _emit(isBusy: true);
    final answer = await _staff.saveAccess(_practiceId, state.changes);
    if (isClosed) return answer is Ok;
    // The changes leave the state when the saved access arrives.
    _emit(isBusy: false);
    return answer is Ok;
  }

  @override
  Future<void> close() {
    unawaited(_access.cancel());
    return super.close();
  }
}
