import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:intl/intl.dart';

extension InventoryLabels on AppLocalizations {
  String categoryName(ProductCategory category) => switch (category) {
    ProductCategory.restoration => stockCategoryRestoration,
    ProductCategory.anesthesia => stockCategoryAnesthesia,
    ProductCategory.hygiene => stockCategoryHygiene,
    ProductCategory.instruments => stockCategoryInstruments,
    ProductCategory.prosthesis => stockCategoryProsthesis,
    ProductCategory.other => stockCategoryOther,
  };

  String reasonName(MovementReason reason) => switch (reason) {
    MovementReason.received => stockReceived,
    MovementReason.used => stockUsed,
    MovementReason.correction => stockCorrection,
  };

  ({String label, DfIcons icon, DfTone tone}) levelOf(StockLevel level) =>
      switch (level) {
        StockLevel.inStock => (
          label: stockIn,
          icon: DfIcons.check,
          tone: DfTone.positive,
        ),
        StockLevel.low => (
          label: stockLow,
          icon: DfIcons.warning,
          tone: DfTone.attention,
        ),
        StockLevel.out => (
          label: stockOut,
          icon: DfIcons.close,
          tone: DfTone.alert,
        ),
      };

  /// What has run out, then what is running low. At most three names of each.
  String orderSummary(List<Product> toOrder) => [
    for (final (level, sentence) in [
      (StockLevel.out, stockAlertOut),
      (StockLevel.low, stockAlertLow),
    ])
      if (toOrder.where((p) => p.level == level).toList() case final products
          when products.isNotEmpty)
        sentence(
          [
            for (final product in products.take(3)) isolate(product.name),
            if (products.length > 3) stockAndOthers(products.length - 3),
          ].join(listSeparator),
        ),
  ].join(' ');
}

/// "03/2028", as on the boxes.
String expiryText(DateTime day) =>
    isolateLtr(DateFormat('MM/yyyy').format(day));

/// "+4" or "-1", in this order in Arabic too.
String deltaText(int delta) => isolateLtr(delta > 0 ? '+$delta' : '$delta');
