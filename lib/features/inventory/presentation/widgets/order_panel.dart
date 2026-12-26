import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/utils/csv.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:dentalflow/features/inventory/presentation/inventory_labels.dart';
import 'package:material_ui/material_ui.dart';

/// The list to send to the suppliers. Nothing is ordered from here.
Future<void> showOrder(
  BuildContext context,
  List<Product> products,
  DocumentOutput output,
) => showDfPanel<void>(
  context,
  title: context.l10n.prepareOrder,
  builder: (_) => _OrderPanel(products, output),
);

class _OrderPanel extends StatefulWidget {
  const _OrderPanel(this.products, this.output);

  final List<Product> products;
  final DocumentOutput output;

  @override
  State<_OrderPanel> createState() => _OrderPanelState();
}

class _OrderPanelState extends State<_OrderPanel> {
  late final _quantities = {
    for (final product in widget.products) product: product.suggestedOrder,
  };

  /// Those without a supplier last.
  late final _bySupplier = () {
    final groups = <String, List<Product>>{};
    for (final product in widget.products) {
      (groups[product.supplier] ??= []).add(product);
    }
    return groups.entries.toList()..sort(
      (a, b) => a.key.isEmpty != b.key.isEmpty
          ? (a.key.isEmpty ? 1 : -1)
          : a.key.toLowerCase().compareTo(b.key.toLowerCase()),
    );
  }();

  void _add(Product product, int step) =>
      setState(() => _quantities[product] = _quantities[product]! + step);

  Future<void> _export() async {
    final l10n = context.l10n;
    final worked = await widget.output.shareFile(
      Csv.encode([
        [
          l10n.productSupplier,
          l10n.product,
          l10n.productCategory,
          l10n.stockIn,
          l10n.productQuantity,
        ],
        for (final MapEntry(key: supplier, value: products) in _bySupplier)
          for (final product in products)
            if (_quantities[product]! > 0)
              [
                supplier,
                product.name,
                l10n.categoryName(product.category),
                '${product.onHand}',
                '${_quantities[product]}',
              ],
      ]),
      '${l10n.orderFile}.csv',
      Csv.mimeType,
    );
    if (!mounted) return;
    worked ? Navigator.pop(context) : showDfToast(context, l10n.exportFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        Text(l10n.orderHelp, style: context.type.bodySmall),
        for (final MapEntry(key: supplier, value: products) in _bySupplier)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.sm,
            children: [
              Text(
                supplier.isEmpty ? l10n.orderNoSupplier : supplier,
                style: context.type.titleMedium,
              ),
              for (final product in products)
                Row(
                  spacing: Space.xs,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(product.name, style: context.type.titleSmall),
                          Text(
                            l10n.orderInStock(product.onHand),
                            style: context.type.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    DfIconButton(
                      icon: DfIcons.minus,
                      label: l10n.stockLess,
                      onPressed: _quantities[product]! > 0
                          ? () => _add(product, -1)
                          : null,
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 28),
                      child: Text(
                        '${_quantities[product]}',
                        textAlign: TextAlign.center,
                        style: context.type.titleMedium,
                      ),
                    ),
                    DfIconButton(
                      icon: DfIcons.plus,
                      label: l10n.stockMore,
                      onPressed: () => _add(product, 1),
                    ),
                  ],
                ),
            ],
          ),
        DfButton(
          label: l10n.orderExport,
          icon: DfIcons.download,
          size: DfButtonSize.large,
          onPressed: _quantities.values.any((quantity) => quantity > 0)
              ? _export
              : null,
        ),
      ],
    );
  }
}
