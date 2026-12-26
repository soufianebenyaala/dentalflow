import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:equatable/equatable.dart';

/// A line of the patient list.
class PatientSummary extends Equatable {
  const PatientSummary({
    required this.patient,
    this.balance = Money.zero,
    this.lastVisit,
  });

  final Patient patient;

  /// Left to pay on issued invoices. Zero for people without access to billing,
  /// because their device does not receive invoices.
  final Money balance;
  final DateTime? lastVisit;

  @override
  List<Object?> get props => [patient, balance, lastVisit];
}

enum TimelineKind { created, appointment, consultation }

class TimelineEvent extends Equatable {
  const TimelineEvent({required this.kind, required this.at, this.label});

  final TimelineKind kind;
  final DateTime at;

  /// Reason of the visit or diagnosis.
  final String? label;

  @override
  List<Object?> get props => [kind, at, label];
}

/// A patient with their history, most recent first.
class PatientRecord extends Equatable {
  const PatientRecord({required this.summary, this.timeline = const []});

  final PatientSummary summary;
  final List<TimelineEvent> timeline;

  Patient get patient => summary.patient;

  @override
  List<Object?> get props => [summary, timeline];
}
