import 'package:dentalflow/core/utils/money.dart';
import 'package:equatable/equatable.dart';

enum ServiceCategory {
  prevention('prevention'),
  care('care'),
  surgery('surgery'),
  prosthesis('prosthesis'),
  orthodontics('orthodontics'),
  imaging('imaging'),
  other('other');

  const ServiceCategory(this.code);

  /// Name on the server.
  final String code;

  static ServiceCategory of(String code) =>
      values.where((category) => category.code == code).firstOrNull ?? other;
}

/// A treatment of the catalogue. Its price is only the one proposed: a plan
/// keeps the price of the day it was made.
class CareService extends Equatable {
  const CareService({
    required this.id,
    required this.name,
    this.category = ServiceCategory.care,
    this.durationMinutes = 30,
    this.sessions = 1,
    this.price = Money.zero,
  });

  final String id;
  final String name;
  final ServiceCategory category;
  final int durationMinutes;
  final int sessions;
  final Money price;

  @override
  List<Object?> get props => [
    id,
    name,
    category,
    durationMinutes,
    sessions,
    price,
  ];
}
