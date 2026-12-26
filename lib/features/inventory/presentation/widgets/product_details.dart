import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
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
import 'package:dentalflow/features/inventory/presentation/cubit/stock_count_cubit.dart';
import 'package:dentalflow/features/inventory/presentation/inventory_labels.dart';
import 'package:dentalflow/features/inventory/presentation/widgets/product_list.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Gives the counter of [product] to what shows it.
class StockCountScope extends StatelessWidget {
  StockCountScope(this.product, {required this.child})
    : super(key: ValueKey(product.id));

  final Product product;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final inventory = context.read<InventoryCubit>();
    return BlocProvider(
      create: (_) => StockCountCubit(
        (delta, reason, note) =>
            inventory.move(product.id, delta, reason, note: note),
      ),
      child: child,
    );
  }
}

class SaveStockButton extends StatelessWidget {
  const SaveStockButton({super.key});

  Future<void> _save(BuildContext context) async {
    final l10n = context.l10n;
    final saved = await context.read<StockCountCubit>().save();
    if (saved != null && context.mounted) {
      showDfToast(context, saved ? l10n.stockSaved : l10n.errorStorage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = context.watch<StockCountCubit>().state;
    return DfButton(
      label: context.l10n.saveStock,
      size: DfButtonSize.large,
      expand: true,
      busy: count.isBusy,
      onPressed: count.delta == 0 ? null : () => _save(context),
    );
  }
}

class ProductDetails extends StatelessWidget {
  const ProductDetails(this.product, {super.key, this.compact = false});

  final Product product;

  /// In the panel beside the table: one card, with the button to save inside.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final facts = _Facts(product);
    final movements = _Movements(product.movements);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 7,
          children: [
            LevelBadge(product),
            Text(
              product.name,
              style: compact
                  ? context.type.titleMedium
                  : context.type.headlineSmall,
            ),
            if (!compact)
              Text(
                l10n.categoryName(product.category),
                style: context.type.bodyMedium!.copyWith(
                  color: context.colors.secondary,
                ),
              ),
          ],
        ),
        if (product.onHand < 0)
          DfAlert(
            title: l10n.stockNegativeTitle,
            body: l10n.stockNegativeBody,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        if (compact) ...[
          _Counter(product, compact: true),
          const SaveStockButton(),
          facts,
        ] else ...[
          DfCard(
            padding: const EdgeInsets.all(Space.lg),
            child: _Counter(product),
          ),
          DfCard(
            padding: const EdgeInsets.symmetric(horizontal: Space.lg),
            child: facts,
          ),
        ],
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.sm,
          children: [
            Text(
              l10n.stockMovements,
              style: compact
                  ? context.type.titleSmall
                  : context.type.titleMedium,
            ),
            if (product.movements.isEmpty)
              Text(l10n.stockNoMovement, style: context.type.bodySmall)
            else if (compact)
              movements
            else
              DfCard(
                padding: const EdgeInsets.symmetric(horizontal: Space.lg),
                child: movements,
              ),
          ],
        ),
      ],
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter(this.product, {this.compact = false});

  final Product product;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.watch<StockCountCubit>();
    final count = cubit.state;
    final quantity = product.onHand + count.delta;
    final size = compact ? 44.0 : 56.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        Row(
          spacing: Space.md,
          children: [
            DfIconButton(
              icon: DfIcons.minus,
              label: l10n.stockLess,
              outlined: true,
              size: size,
              onPressed: quantity > 0
                  ? () => cubit.change(count.delta - 1)
                  : null,
            ),
            Expanded(
              child: Column(
                children: [
                  _QuantityField(
                    quantity,
                    compact: compact,
                    onChanged: (value) => cubit.change(value - product.onHand),
                  ),
                  if (!compact)
                    Text(
                      l10n.stockThreshold(product.threshold),
                      textAlign: TextAlign.center,
                      style: context.type.bodySmall,
                    ),
                ],
              ),
            ),
            DfIconButton(
              icon: DfIcons.plus,
              label: l10n.stockMore,
              outlined: true,
              size: size,
              onPressed: quantity < Product.maxQuantity
                  ? () => cubit.change(count.delta + 1)
                  : null,
            ),
          ],
        ),
        if (!compact) StockBar(product, onHand: quantity),
        if (!compact || count.delta != 0)
          DfChips<MovementReason>(
            label: l10n.stockReason,
            value: count.reason,
            options: {
              for (final reason in MovementReason.values)
                reason: l10n.reasonName(reason),
            },
            onChanged: cubit.explain,
          ),
        if (count.delta != 0)
          DfTextField(
            label: l10n.stockNote,
            hint: l10n.stockNoteHint,
            initialValue: count.note,
            onChanged: cubit.write,
          ),
      ],
    );
  }
}

/// The quantity, which can also be typed: a delivery is rarely one box.
class _QuantityField extends StatefulWidget {
  const _QuantityField(
    this.quantity, {
    required this.compact,
    required this.onChanged,
  });

  final int quantity;
  final bool compact;
  final ValueChanged<int> onChanged;

  @override
  State<_QuantityField> createState() => _QuantityFieldState();
}

class _QuantityFieldState extends State<_QuantityField> {
  late final _text = TextEditingController(text: '${widget.quantity}');

  @override
  void didUpdateWidget(_QuantityField old) {
    super.didUpdateWidget(old);
    // An empty field stays empty while someone types.
    if (widget.quantity != old.quantity &&
        int.tryParse(_text.text) != widget.quantity) {
      _text.text = '${widget.quantity}';
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.productQuantity,
    child: TextField(
      controller: _text,
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(5),
      ],
      style: context.type.displaySmall!.copyWith(
        fontSize: widget.compact ? 32 : 46,
        height: 1.1,
      ),
      decoration: const InputDecoration(
        isCollapsed: true,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
      ),
      onChanged: (text) {
        if (int.tryParse(text) case final value?) widget.onChanged(value);
      },
    ),
  );
}

class _Facts extends StatelessWidget {
  const _Facts(this.product);

  final Product product;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final today = context.select((InventoryCubit c) => c.state.today);
    final expired = product.isExpired(today);
    final facts = [
      (l10n.productSupplier, product.supplier, false),
      (
        l10n.productExpiry,
        switch (product.expiresOn) {
          null => '',
          final day when expired =>
            '${Dates.month(day, l10n.localeName)}'
                '${l10n.listSeparator}${l10n.productExpired}',
          final day => Dates.month(day, l10n.localeName),
        },
        expired,
      ),
      (l10n.productPrice, product.price?.format(l10n.localeName) ?? '', false),
    ];
    return Column(
      children: [
        for (final (index, (label, value, alert)) in facts.indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              border: index == facts.length - 1
                  ? null
                  : Border(bottom: BorderSide(color: context.colors.line)),
            ),
            child: Row(
              spacing: Space.lg,
              children: [
                Text(label, style: context.type.bodySmall),
                Expanded(
                  child: Text(
                    value.isEmpty ? '-' : value,
                    textAlign: TextAlign.end,
                    style: context.type.titleSmall!.copyWith(
                      color: alert ? context.colors.onAlert : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Movements extends StatelessWidget {
  const _Movements(this.movements);

  static const _shown = 20;

  final List<StockMovement> movements;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rows = movements.take(_shown).toList();
    return Column(
      children: [
        for (final movement in rows)
          DfListRow(
            title: [
              l10n.reasonName(movement.reason),
              if (movement.note.isNotEmpty) isolate(movement.note),
            ].join(l10n.listSeparator),
            subtitle: [
              isolate(
                Dates.dayMonth(movement.movedAt.toLocal(), l10n.localeName),
              ),
              if (movement.memberName case final name?) isolate(name),
              if (movement.isRefused) l10n.stockRefused,
            ].join(l10n.listSeparator),
            icon: movement.delta > 0 ? DfIcons.plus : DfIcons.minus,
            last: movement == rows.last,
            trailing: Text(
              deltaText(movement.delta),
              style: context.type.titleMedium!.copyWith(
                decoration: movement.isRefused
                    ? TextDecoration.lineThrough
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}
