import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:dentalflow/features/inventory/presentation/cubit/inventory_cubit.dart';
import 'package:dentalflow/features/inventory/presentation/inventory_labels.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// A new product, or the one of [productId].
class ProductFormPage extends StatelessWidget {
  const ProductFormPage({super.key, this.productId});

  final String? productId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // The fields are filled once. What arrives later does not erase them.
    final ready = context.select(
      (InventoryCubit c) => productId == null || c.state.all != null,
    );
    final product = context.read<InventoryCubit>().state.find(productId);
    final title = productId == null ? l10n.newProduct : l10n.editProduct;
    final back = productId == null
        ? Routes.inventory
        : Routes.product(productId!);
    final parent = (
      label: l10n.navInventory,
      current: title,
      onOpen: () => context.go(back),
    );
    if (productId == null || product != null) {
      return DfPage(
        title: title,
        parent: parent,
        scrollable: false,
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: _Form(product),
          ),
        ),
      );
    }
    return DfPage(
      title: title,
      parent: parent,
      child: ready
          ? DfMessageState(
              icon: DfIcons.search,
              title: l10n.productMissing,
              body: l10n.productMissingBody,
            )
          : DfListSkeleton(label: l10n.openingData),
    );
  }
}

class _Form extends StatefulWidget {
  const _Form(this.product);

  final Product? product;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late final _name = TextEditingController(text: widget.product?.name);
  final _quantity = TextEditingController(text: '0');
  late final _threshold = TextEditingController(
    text: '${widget.product?.threshold ?? 5}',
  );
  late final _supplier = TextEditingController(text: widget.product?.supplier);
  late final _expiry = TextEditingController(
    text: switch (widget.product?.expiresOn) {
      null => '',
      final day => DateFormat('MM/yyyy').format(day),
    },
  );
  late final _price = TextEditingController(
    text: switch (widget.product?.price) {
      null => '',
      final price =>
        (price.millimes / 1000).toStringAsFixed(3).replaceAll('.', ','),
    },
  );
  late ProductCategory _category =
      widget.product?.category ?? ProductCategory.restoration;
  bool _isChecked = false;
  bool _isBusy = false;

  @override
  void dispose() {
    for (final field in [
      _name,
      _quantity,
      _threshold,
      _supplier,
      _expiry,
      _price,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  bool get _isNew => widget.product == null;

  /// The last day of a month written "3/2028".
  static DateTime? _month(String text) {
    final match = RegExp(r'^(0?[1-9]|1[0-2])\s*[/.-]\s*(20\d\d)$')
        .firstMatch(text.trim());
    return match == null
        ? null
        : DateTime.utc(int.parse(match[2]!), int.parse(match[1]!) + 1, 0);
  }

  String? _nameError(AppLocalizations l10n) =>
      _name.text.trim().isEmpty ? l10n.fieldRequired : null;

  String? _numberError(AppLocalizations l10n, TextEditingController field) =>
      int.tryParse(field.text) == null ? l10n.quantityInvalid : null;

  String? _expiryError(AppLocalizations l10n) =>
      _expiry.text.trim().isEmpty || _month(_expiry.text) != null
      ? null
      : l10n.productExpiryInvalid;

  String? _priceError(AppLocalizations l10n) =>
      _price.text.trim().isEmpty || Money.tryParse(_price.text) != null
      ? null
      : l10n.invalidAmount;

  Future<void> _save() async {
    if (_isBusy) return;
    final l10n = context.l10n;
    setState(() => _isChecked = true);
    if ([
      _nameError(l10n),
      _numberError(l10n, _quantity),
      _numberError(l10n, _threshold),
      _expiryError(l10n),
      _priceError(l10n),
    ].any((error) => error != null)) {
      return;
    }
    setState(() => _isBusy = true);
    final cubit = context.read<InventoryCubit>();
    final product = Product(
      id: widget.product?.id ?? cubit.newProductId(),
      name: _name.text.trim(),
      category: _category,
      threshold: int.parse(_threshold.text),
      supplier: _supplier.text.trim(),
      expiresOn: _month(_expiry.text),
      price: Money.tryParse(_price.text),
    );
    final saved = _isNew
        ? await cubit.add(product, quantity: int.parse(_quantity.text))
        : await cubit.save(product);
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (!saved) return showDfToast(context, l10n.errorStorage);
    showDfToast(context, _isNew ? l10n.productAdded : l10n.productSaved);
    context.go(_isNew ? Routes.inventory : Routes.product(product.id));
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final confirmed = await showDfPanel<bool>(
      context,
      title: l10n.deleteProductTitle,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.lg,
        children: [
          Text(l10n.deleteProductBody),
          DfButton(
            label: l10n.deleteProduct,
            kind: DfButtonKind.destructive,
            size: DfButtonSize.large,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final deleted = await context.read<InventoryCubit>().delete(
      widget.product!,
    );
    if (!mounted) return;
    showDfToast(context, deleted ? l10n.productDeleted : l10n.errorStorage);
    if (deleted) context.go(Routes.inventory);
  }

  Widget _number(String label, TextEditingController field) => DfTextField(
    label: label,
    controller: field,
    error: _isChecked ? _numberError(context.l10n, field) : null,
    textDirection: TextDirection.ltr,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(5),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget pair(Widget first, Widget second) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.md,
      children: [
        Expanded(child: first),
        Expanded(child: second),
      ],
    );
    final threshold = _number(l10n.productThreshold, _threshold);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.lg,
              children: [
                DfTextField(
                  label: l10n.productName,
                  controller: _name,
                  hint: l10n.productNameHint,
                  isRequired: true,
                  error: _isChecked ? _nameError(l10n) : null,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(Product.maxName),
                  ],
                ),
                DfSelect<ProductCategory>(
                  label: l10n.productCategory,
                  value: _category,
                  options: {
                    for (final category in ProductCategory.values)
                      category: l10n.categoryName(category),
                  },
                  onChanged: (category) => setState(() => _category = category),
                ),
                if (_isNew)
                  pair(_number(l10n.productQuantity, _quantity), threshold)
                else
                  threshold,
                DfTextField(
                  label: l10n.productSupplier,
                  controller: _supplier,
                  hint: l10n.productSupplierHint,
                  inputFormatters: [LengthLimitingTextInputFormatter(200)],
                ),
                pair(
                  DfTextField(
                    label: l10n.productExpiry,
                    controller: _expiry,
                    hint: l10n.productExpiryHint,
                    error: _isChecked ? _expiryError(l10n) : null,
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.datetime,
                  ),
                  DfTextField(
                    label: l10n.productPriceField,
                    controller: _price,
                    hint: '0,000',
                    error: _isChecked ? _priceError(l10n) : null,
                    textDirection: TextDirection.ltr,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                if (!_isNew)
                  DfButton(
                    label: l10n.deleteProduct,
                    icon: DfIcons.trash,
                    kind: DfButtonKind.destructive,
                    onPressed: _delete,
                  ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: DfButton(
            label: _isNew ? l10n.addToStock : l10n.save,
            size: DfButtonSize.large,
            expand: true,
            busy: _isBusy,
            onPressed: _save,
          ),
        ),
      ],
    );
  }
}
