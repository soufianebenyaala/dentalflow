import 'package:dentalflow/core/utils/money.dart';
import 'package:equatable/equatable.dart';

/// The names are those of the server.
enum ProductCategory {
  restoration,
  anesthesia,
  hygiene,
  instruments,
  prosthesis,
  other,
}

enum StockLevel { inStock, low, out }

/// The names are those of the server.
enum MovementReason {
  received,
  used,
  correction;

  /// A reception adds and a use removes. A correction does either.
  bool allows(int delta) => switch (this) {
    received => delta > 0,
    used => delta < 0,
    correction => delta != 0,
  };

  /// This reason, or the usual one for [delta] when it cannot explain it.
  MovementReason fitting(int delta) => delta == 0 || allows(delta)
      ? this
      : delta > 0
      ? received
      : used;
}

/// One change of the stock. It is never changed: a mistake is corrected by
/// another movement.
class StockMovement extends Equatable {
  const StockMovement({
    required this.id,
    required this.delta,
    required this.reason,
    required this.movedAt,
    this.note = '',
    this.memberName,
    this.isRefused = false,
  });

  final String id;
  final int delta;
  final MovementReason reason;
  final DateTime movedAt;
  final String note;

  /// Null for someone who left the practice.
  final String? memberName;

  /// The server refused it: it does not count.
  final bool isRefused;

  @override
  List<Object?> get props => [
    id,
    delta,
    reason,
    movedAt,
    note,
    memberName,
    isRefused,
  ];
}

class Product extends Equatable {
  const Product({
    required this.id,
    required this.name,
    this.category = ProductCategory.other,
    this.threshold = 0,
    this.supplier = '',
    this.expiresOn,
    this.price,
    this.movements = const [],
  });

  static const maxName = 200;

  /// Of a quantity or a threshold.
  static const maxQuantity = 99999;

  final String id;
  final String name;
  final ProductCategory category;

  /// Below it, the product has to be ordered.
  final int threshold;

  /// The name of the supplier, or an empty text.
  final String supplier;

  /// The last day of the month printed on the box.
  final DateTime? expiresOn;
  final Money? price;

  /// The latest first.
  final List<StockMovement> movements;

  /// The sum of the movements, those waiting to be sent included. Below zero
  /// when two devices used the same box offline: someone has to count.
  int get onHand => movements.fold(
    0,
    (sum, movement) => movement.isRefused ? sum : sum + movement.delta,
  );

  StockLevel get level => switch (onHand) {
    <= 0 => StockLevel.out,
    final quantity when quantity < threshold => StockLevel.low,
    _ => StockLevel.inStock,
  };

  bool get isToOrder => level != StockLevel.inStock;

  /// Brings the stock to twice the threshold, so that it does not have to be
  /// ordered again at once.
  int get suggestedOrder => switch (threshold * 2 - onHand) {
    < 1 => 1,
    final quantity => quantity,
  };

  bool isExpired(DateTime today) =>
      expiresOn?.isBefore(DateTime.utc(today.year, today.month, today.day)) ??
      false;

  @override
  List<Object?> get props => [
    id,
    name,
    category,
    threshold,
    supplier,
    expiresOn,
    price,
    movements,
  ];
}
