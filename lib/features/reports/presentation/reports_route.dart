import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:dentalflow/features/inventory/domain/inventory_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:dentalflow/features/reports/presentation/cubit/reports_cubit.dart';
import 'package:dentalflow/features/reports/presentation/pages/reports_page.dart';
import 'package:dentalflow/features/treatments/domain/treatment_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

GoRoute reportsRoute({
  required AppointmentRepository appointments,
  required InvoiceRepository invoices,
  required TreatmentPlanRepository plans,
  required PatientRepository patients,
  required InventoryRepository inventory,
  required PracticeRepository practices,
  required DocumentOutput output,
  required DateTime Function() now,
}) => GoRoute(
  path: Routes.reports,
  builder: (_, _) => PracticeScope(
    practices: practices,
    permission: Permission.financialReports,
    builder: (context, practiceId) {
      final access = context.watch<AccessCubit>().state ?? const {};
      return BlocProvider(
        key: ValueKey(Object.hashAllUnordered(access)),
        create: (_) => ReportsCubit(
          appointments: appointments,
          invoices: invoices,
          plans: plans,
          patients: patients,
          inventory: inventory,
          practiceId: practiceId,
          access: access,
          now: now,
        ),
        child: ReportsPage(output: output),
      );
    },
  ),
);
