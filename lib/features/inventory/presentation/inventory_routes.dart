import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/features/inventory/domain/inventory_repository.dart';
import 'package:dentalflow/features/inventory/presentation/cubit/inventory_cubit.dart';
import 'package:dentalflow/features/inventory/presentation/pages/inventory_page.dart';
import 'package:dentalflow/features/inventory/presentation/pages/product_form_page.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The list and a product share one page, so that opening another product
/// keeps the place in the list.
List<GoRoute> inventoryRoutes({
  required InventoryRepository inventory,
  required PracticeRepository practices,
  required DocumentOutput output,
  required String Function() newId,
  required DateTime Function() now,
}) {
  Widget scope(Widget child) => PracticeScope(
    practices: practices,
    permission: Permission.inventory,
    builder: (_, practiceId) => BlocProvider(
      create: (_) => InventoryCubit(
        inventory,
        practiceId: practiceId,
        newId: newId,
        now: now,
      ),
      child: child,
    ),
  );

  Page<void> list(GoRouterState state) => MaterialPage(
    key: const ValueKey('inventory'),
    child: scope(
      InventoryPage(
        output: output,
        productId: state.pathParameters['productId'],
      ),
    ),
  );

  Widget form(GoRouterState state) =>
      scope(ProductFormPage(productId: state.pathParameters['productId']));

  return [
    GoRoute(
      path: Routes.inventory,
      pageBuilder: (_, state) => list(state),
      routes: [
        GoRoute(path: 'new', builder: (_, state) => form(state)),
        GoRoute(path: ':productId/edit', builder: (_, state) => form(state)),
      ],
    ),
    GoRoute(
      path: '${Routes.inventory}/:productId',
      pageBuilder: (_, state) => list(state),
    ),
  ];
}
