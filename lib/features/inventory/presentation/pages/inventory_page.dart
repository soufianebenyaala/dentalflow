import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:dentalflow/features/inventory/presentation/cubit/inventory_cubit.dart';
import 'package:dentalflow/features/inventory/presentation/inventory_labels.dart';
import 'package:dentalflow/features/inventory/presentation/widgets/order_panel.dart';
import 'package:dentalflow/features/inventory/presentation/widgets/product_details.dart';
import 'package:dentalflow/features/inventory/presentation/widgets/product_list.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The stock. A wide window shows one product beside the others.
class InventoryPage extends StatelessWidget {
  const InventoryPage({super.key, required this.output, this.productId});

  static const _wide = 960.0;

  final DocumentOutput output;
  final String? productId;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= _wide;
      return productId != null && !wide
          ? BackTo(() => context.go(Routes.inventory), child: _single(context))
          : _list(context, wide: wide);
    },
  );

  Widget _list(BuildContext context, {required bool wide}) {
    final l10n = context.l10n;
    final state = context.watch<InventoryCubit>().state;
    final desktop = Breakpoint.isDesktop(context);
    void create() => context.go(Routes.newProduct);
    final selected = state.find(productId) ?? state.products.firstOrNull;
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        const ProductFilters(),
        ProductList(table: desktop),
      ],
    );
    return DfPage(
      title: l10n.navInventory,
      actions: [
        if (desktop)
          DfButton(
            label: l10n.addProduct,
            icon: DfIcons.plus,
            onPressed: create,
          )
        else
          DfIconButton(
            icon: DfIcons.plus,
            label: l10n.addProduct,
            filled: true,
            onPressed: create,
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.lg,
        children: [
          if (state.toOrder.isNotEmpty) _ToOrder(state.toOrder, output),
          if (wide && selected != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.xl,
              children: [
                Expanded(child: list),
                SizedBox(
                  width: 300,
                  child: DfCard(
                    child: StockCountScope(
                      selected,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: Space.md,
                        children: [
                          ProductDetails(selected, compact: true),
                          DfButton(
                            label: l10n.editProduct,
                            icon: DfIcons.edit,
                            kind: DfButtonKind.ghost,
                            onPressed: () =>
                                context.go(Routes.editProduct(selected.id)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            )
          else
            list,
        ],
      ),
    );
  }

  Widget _single(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<InventoryCubit>().state;
    final product = state.find(productId);
    final parent = (
      label: l10n.navInventory,
      current: product?.name ?? l10n.product,
      onOpen: () => context.go(Routes.inventory),
    );
    if (product == null) {
      return DfPage(
        title: l10n.product,
        parent: parent,
        child: state.all == null && !state.failed
            ? DfListSkeleton(label: l10n.openingData)
            : DfMessageState(
                icon: DfIcons.search,
                title: l10n.productMissing,
                body: l10n.productMissingBody,
              ),
      );
    }
    return DfPage(
      title: l10n.product,
      parent: parent,
      scrollable: false,
      actions: [
        DfIconButton(
          icon: DfIcons.edit,
          label: l10n.editProduct,
          outlined: true,
          onPressed: () => context.go(Routes.editProduct(product.id)),
        ),
      ],
      child: StockCountScope(
        product,
        child: Column(
          spacing: Space.md,
          children: [
            Expanded(
              child: SingleChildScrollView(child: ProductDetails(product)),
            ),
            const SafeArea(top: false, child: SaveStockButton()),
          ],
        ),
      ),
    );
  }
}

class _ToOrder extends StatelessWidget {
  const _ToOrder(this.products, this.output);

  final List<Product> products;
  final DocumentOutput output;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final alert = DfAlert(
      title: l10n.stockAlertTitle(products.length),
      body: l10n.orderSummary(products),
      icon: DfIcons.box,
      tone: DfTone.attention,
    );
    final prepare = DfButton(
      label: l10n.prepareOrder,
      kind: DfButtonKind.secondary,
      onPressed: () => showOrder(context, products, output),
    );
    return Breakpoint.isDesktop(context)
        ? Row(
            spacing: Space.md,
            children: [
              Expanded(child: alert),
              prepare,
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.sm,
            children: [alert, prepare],
          );
  }
}
