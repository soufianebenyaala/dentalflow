import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:dentalflow/features/dashboard/domain/activity.dart';
import 'package:dentalflow/features/dashboard/presentation/cubit/dashboard_cubit.dart';
import 'package:dentalflow/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:dentalflow/features/inventory/domain/inventory_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

GoRoute dashboardRoute({
  required AppointmentRepository appointments,
  required PatientRepository patients,
  required InvoiceRepository invoices,
  required InventoryRepository inventory,
  required ActivityRepository activity,
  required PracticeRepository practices,
  required String? Function() memberName,
  required DateTime Function() now,
}) => GoRoute(
  path: Routes.home,
  builder: (_, _) => PracticeScope(
    practices: practices,
    builder: (context, practiceId) {
      final access = context.watch<AccessCubit>().state ?? const {};
      final name = memberName() ?? '';
      return BlocProvider(
        // Another role reads other things.
        key: ValueKey(Object.hashAllUnordered(access)),
        create: (_) => DashboardCubit(
          appointments: appointments,
          patients: patients,
          invoices: invoices,
          inventory: inventory,
          activity: activity,
          practiceId: practiceId,
          access: access,
          memberName: name,
          now: now,
        ),
        child: DashboardPage(memberName: name),
      );
    },
  ),
);
