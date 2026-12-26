import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:equatable/equatable.dart';

enum ItemStatus {
  planned('planned'),
  inProgress('in_progress'),
  done('done'),
  cancelled('cancelled');

  const ItemStatus(this.code);

  /// Name on the server.
  final String code;

  static ItemStatus of(String code) =>
      values.where((status) => status.code == code).firstOrNull ?? planned;
}

class TreatmentItem extends Equatable {
  const TreatmentItem({
    required this.id,
    required this.label,
    this.serviceId,
    this.durationMinutes,
    this.dentistName,
    this.tooth,
    this.surfaces = const {},
    this.price = Money.zero,
    this.status = ItemStatus.planned,
    this.createdAt,
    this.completedAt,
  });

  final String id;
  final String label;
  final String? serviceId;

  /// Of the catalogue, when the treatment comes from it.
  final int? durationMinutes;

  /// Who did it.
  final String? dentistName;
  final Tooth? tooth;
  final Set<ToothSurface> surfaces;

  /// Of the day it was added: the catalogue may change later.
  final Money price;
  final ItemStatus status;
  final DateTime? createdAt;
  final DateTime? completedAt;

  bool get isDone => status == ItemStatus.done;

  TreatmentItem withStatus(ItemStatus status, {DateTime? completedAt}) =>
      TreatmentItem(
        id: id,
        label: label,
        serviceId: serviceId,
        durationMinutes: durationMinutes,
        dentistName: dentistName,
        tooth: tooth,
        surfaces: surfaces,
        price: price,
        status: status,
        createdAt: createdAt,
        completedAt: completedAt,
      );

  @override
  List<Object?> get props => [
    id,
    label,
    serviceId,
    durationMinutes,
    dentistName,
    tooth,
    surfaces,
    price,
    status,
    createdAt,
    completedAt,
  ];
}

/// Where a plan is. That it is finished comes from its treatments and is never
/// written, so that two devices cannot disagree about it.
enum PlanStage { waiting, accepted, completed, cancelled }

class TreatmentPlan extends Equatable {
  const TreatmentPlan({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.title,
    this.acceptedAt,
    this.isCancelled = false,
    this.items = const [],
    this.paid = Money.zero,
    this.createdAt,
  });

  final String id;
  final String patientId;
  final String patientName;
  final String title;
  final DateTime? acceptedAt;
  final bool isCancelled;

  /// Without the cancelled treatments.
  final List<TreatmentItem> items;

  /// On the invoices of this plan. Zero for people without access to billing,
  /// because their device does not receive invoices.
  final Money paid;
  final DateTime? createdAt;

  int get doneCount => items.where((item) => item.isDone).length;
  Money get total => items.fold(Money.zero, (sum, item) => sum + item.price);
  double get progress => items.isEmpty ? 0 : doneCount / items.length;

  PlanStage get stage => switch (this) {
    _ when isCancelled => PlanStage.cancelled,
    _ when acceptedAt == null => PlanStage.waiting,
    _ when items.isNotEmpty && doneCount == items.length => PlanStage.completed,
    _ => PlanStage.accepted,
  };

  /// New treatments can still join it.
  bool get isOpen => stage == PlanStage.waiting || stage == PlanStage.accepted;

  @override
  List<Object?> get props => [
    id,
    patientId,
    patientName,
    title,
    acceptedAt,
    isCancelled,
    items,
    paid,
    createdAt,
  ];
}
