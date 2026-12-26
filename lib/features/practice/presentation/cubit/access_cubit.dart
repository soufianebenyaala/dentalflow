import 'dart:async';

import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// What the person may do in the practice on screen. Null until it
/// is known.
class AccessCubit extends Cubit<Set<Permission>?> {
  AccessCubit(Stream<Set<Permission>> permissions) : super(null) {
    _subscription = permissions.listen(emit);
  }

  late final StreamSubscription<Set<Permission>> _subscription;

  bool can(Permission permission) => state?.contains(permission) ?? false;

  @override
  Future<void> close() {
    unawaited(_subscription.cancel());
    return super.close();
  }
}
