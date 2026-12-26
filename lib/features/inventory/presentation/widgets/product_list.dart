import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_table.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:dentalflow/features/inventory/presentation/cubit/inventory_cubit.dart';
import 'package:dentalflow/features/inventory/presentation/inventory_labels.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class ProductFilters extends StatelessWidget {
  const ProductFilters({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final filter = context.select((InventoryCubit c) => c.state.filter);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: Space.sm,
        children: [
          for (final (value, label) in [
            (StockFilter.all, l10n.stockAll),
            (StockFilter.toOrder, l10n.stockToOrder),
            (StockFilter.inStock, l10n.stockIn),
          ])
            DfChip(
              label: label,
              selected: value == filter,
              exclusive: true,
              onTap: () => context.read<InventoryCubit>().show(value),
            ),
        ],
      ),
    );
  }
}

class LevelBadge extends StatelessWidget {
  const LevelBadge(this.product, {super.key});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final (:label, :icon, :tone) = context.l10n.levelOf(product.level);
    return DfBadge(label: label, icon: icon, tone: tone);
  }
}

/// How full the shelf is. The threshold is in the middle.
class StockBar extends StatelessWidget {
  const StockBar(this.product, {super.key, this.onHand, this.small = false});

  final Product product;

  /// Instead of the stock of the product, for one being counted.
  final int? onHand;

  /// In a table: thinner, without the mark of the threshold.
  final bool small;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final quantity = onHand ?? product.onHand;
    final full = switch (product.threshold) {
      0 => quantity > 0 ? 1.0 : 0.0,
      final threshold => (quantity / (2 * threshold)).clamp(0.0, 1.0),
    };
    return ExcludeSemantics(
      child: SizedBox(
        height: small ? 6 : 16,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: full,
                minHeight: small ? 6 : 8,
                backgroundColor: colors.quiet,
                color: small && product.isToOrder
                    ? colors.onAttention
                    : colors.accent,
              ),
            ),
            if (!small && product.threshold > 0)
              Container(width: 2, height: 16, color: colors.heading),
          ],
        ),
      ),
    );
  }
}

/// The products as rows, or as a [table].
class ProductList extends StatelessWidget {
  const ProductList({super.key, this.table = false});

  final bool table;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<InventoryCubit>().state;
    if (state.failed) {
      return DfAlert(
        title: l10n.stockLoadFailed,
        icon: DfIcons.warning,
        tone: DfTone.alert,
      );
    }
    if (state.all == null) return DfListSkeleton(label: l10n.openingData);
    final rows = state.products;
    if (rows.isEmpty) {
      final none = state.all!.isEmpty;
      return DfMessageState(
        icon: DfIcons.box,
        title: none ? l10n.stockEmpty : l10n.stockNoneInFilter,
        body: none ? l10n.stockEmptyBody : '',
      );
    }
    void open(Product product) => context.go(Routes.product(product.id));
    if (table) {
      return DfTable<Product>(
        rows: rows,
        onOpen: open,
        columns: _columns(l10n),
      );
    }
    return DfCard(
      padding: const EdgeInsets.symmetric(horizontal: Space.lg),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final product in rows)
              DfListRow(
                title: product.name,
                subtitle: l10n.categoryName(product.category),
                icon: DfIcons.box,
                last: product == rows.last,
                trailing: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  spacing: Space.xs,
                  children: [
                    Text(
                      isolateLtr('${product.onHand}'),
                      style: context.type.titleMedium,
                    ),
                    LevelBadge(product),
                  ],
                ),
                onTap: () => open(product),
              ),
          ],
        ),
      ),
    );
  }

  List<DfColumn<Product>> _columns(AppLocalizations l10n) => [
    DfColumn(
      label: l10n.product,
      flex: 26,
      cell: (context, row) => Text(row.name, style: context.type.titleSmall),
    ),
    DfColumn(
      label: l10n.productCategory,
      flex: 18,
      cell: (_, row) => Text(l10n.categoryName(row.category)),
    ),
    DfColumn(
      label: l10n.stockColumn,
      flex: 22,
      cell: (context, row) => Row(
        spacing: Space.sm,
        children: [
          Expanded(child: StockBar(row, small: true)),
          Expanded(
            child: Text(
              isolateLtr('${row.onHand} / ${row.threshold}'),
              style: context.type.titleSmall,
            ),
          ),
        ],
      ),
    ),
    DfColumn(
      label: l10n.productExpiry,
      flex: 16,
      cell: (context, row) => ExpiryText(row),
    ),
    DfColumn(
      label: l10n.productSupplier,
      flex: 18,
      cell: (_, row) => Text(row.supplier.isEmpty ? '-' : row.supplier),
    ),
    DfColumn(
      label: l10n.stockState,
      flex: 20,
      cell: (_, row) => LevelBadge(row),
    ),
  ];
}

/// The month of expiry, marked once it is over.
class ExpiryText extends StatelessWidget {
  const ExpiryText(this.product, {super.key});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final today = context.select((InventoryCubit c) => c.state.today);
    final day = product.expiresOn;
    if (day == null) return const Text('-');
    if (!product.isExpired(today)) return Text(expiryText(day));
    return Text(
      '${expiryText(day)}\n${context.l10n.productExpired}',
      style: context.type.bodyMedium!.copyWith(color: context.colors.onAlert),
    );
  }
}
