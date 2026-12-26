import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:equatable/equatable.dart';

enum ActivityKind { payment, prescription, document }

/// Something that was just done in the practice.
class Activity extends Equatable {
  const Activity({
    required this.id,
    required this.kind,
    required this.patientId,
    required this.patientName,
    required this.at,
    this.amount,
    this.document,
  });

  /// Of the payment, the prescription or the document.
  final String id;
  final ActivityKind kind;
  final String patientId;
  final String patientName;
  final DateTime at;

  /// Of a payment.
  final Money? amount;

  /// Of a document.
  final DocumentKind? document;

  @override
  List<Object?> get props => [
    id,
    kind,
    patientId,
    patientName,
    at,
    amount,
    document,
  ];
}

// A contract, like those of the other features.
// ignore: one_member_abstracts
abstract interface class ActivityRepository {
  /// The latest [limit] of each of [kinds] together, the latest first.
  Stream<List<Activity>> watchLatest(
    String practiceId, {
    required Set<ActivityKind> kinds,
    int limit = 3,
  });
}
