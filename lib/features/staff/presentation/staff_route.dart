import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:dentalflow/features/staff/domain/staff_repository.dart';
import 'package:dentalflow/features/staff/presentation/cubit/permissions_cubit.dart';
import 'package:dentalflow/features/staff/presentation/cubit/staff_cubit.dart';
import 'package:dentalflow/features/staff/presentation/pages/permissions_page.dart';
import 'package:dentalflow/features/staff/presentation/pages/staff_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

GoRoute staffRoute({
  required StaffRepository staff,
  required PracticeRepository practices,
}) {
  Widget scope(Widget child) => PracticeScope(
    practices: practices,
    permission: Permission.teamSettings,
    builder: (_, practiceId) => MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => StaffCubit(staff, practices, practiceId: practiceId),
        ),
        BlocProvider(
          create: (_) => PermissionsCubit(staff, practiceId: practiceId),
        ),
      ],
      child: child,
    ),
  );

  return GoRoute(
    path: Routes.staff,
    builder: (_, _) => scope(const StaffPage()),
    routes: [
      GoRoute(
        path: 'permissions',
        builder: (_, _) => scope(const PermissionsPage()),
      ),
    ],
  );
}
