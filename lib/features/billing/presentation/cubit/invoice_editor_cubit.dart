import 'dart:async';

import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/treatments/domain/care_service.dart';
import 'package:dentalflow/features/treatments/domain/treatment_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum InvoiceEditorStatus { loading, missing, editing, saving, issued, left }

class InvoiceEditorState extends Equatable {
  const InvoiceEditorState({
    this.status = InvoiceEditorStatus.loading,
    this.invoice,
    this.patients = const {},
    this.catalog = const [],
    this.finished = const [],
    this.vatRateBp = 0,
    this.isKnown = false,
    this.failure,
  });

  final InvoiceEditorStatus status;
  final Invoice? invoice;

  /// Names by identifier, in order.
  final Map<String, String> patients;
  final List<CareService> catalog;

  /// Finished treatments of the patient that no invoice has.
  final List<BillableCare> finished;
  final int vatRateBp;

  /// The draft was saved before.
  final bool isKnown;
  final Failure? failure;

  bool get canSave =>
      status == InvoiceEditorStatus.editing &&
      invoice != null &&
      invoice!.patientId.isNotEmpty;

  /// Those not on this invoice yet.
  List<BillableCare> get proposed => [
    for (final care in finished)
      if (!invoice!.lines.any(
        (line) => line.treatmentItemId == care.line.treatmentItemId,
      ))
        care,
  ];

  InvoiceEditorState copyWith({
    InvoiceEditorStatus? status,
    Invoice? invoice,
    Map<String, String>? patients,
    List<CareService>? catalog,
    List<BillableCare>? finished,
    int? vatRateBp,
    bool? isKnown,
    Failure? Function()? failure,
  }) => InvoiceEditorState(
    status: status ?? this.status,
    invoice: invoice ?? this.invoice,
    patients: patients ?? this.patients,
    catalog: catalog ?? this.catalog,
    finished: finished ?? this.finished,
    vatRateBp: vatRateBp ?? this.vatRateBp,
    isKnown: isKnown ?? this.isKnown,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => [
    status,
    invoice,
    patients,
    catalog,
    finished,
    vatRateBp,
    isKnown,
    failure,
  ];
}

/// Prepares an invoice. Nothing is saved before the person says so.
class InvoiceEditorCubit extends Cubit<InvoiceEditorState> {
  InvoiceEditorCubit(
    this._invoices, {
    required PatientRepository patients,
    required ServiceRepository services,
    required this._practiceId,
    required this._newId,
    required this._now,
    String? id,
    String? patientId,
    String? planId,
  }) : super(const InvoiceEditorState()) {
    _patients = patients
        .watchAll(_practiceId)
        .listen(
          (all) => emit(
            state.copyWith(
              patients: {for (final p in all) p.patient.id: p.patient.fullName},
            ),
          ),
          onError: (_) {},
        );
    _services = services
        .watchServices(_practiceId)
        .listen((all) => emit(state.copyWith(catalog: all)), onError: (_) {});
    unawaited(_open(id, patientId, planId));
  }

  final InvoiceRepository _invoices;
  final String _practiceId;
  final String Function() _newId;
  final DateTime Function() _now;
  late final StreamSubscription<Object?> _patients;
  late final StreamSubscription<Object?> _services;

  DateTime get today {
    final now = _now().toLocal();
    return DateTime.utc(now.year, now.month, now.day);
  }

  Future<void> _open(String? id, String? patientId, String? planId) async {
    try {
      final profile = await _invoices.watchProfile(_practiceId).first;
      final known = id == null
          ? null
          : (await _invoices.watchAll(_practiceId).first)
                .where((invoice) => invoice.id == id && invoice.isDraft)
                .firstOrNull;
      if (isClosed) return;
      if (id != null && known == null) {
        emit(state.copyWith(status: InvoiceEditorStatus.missing));
        return;
      }
      var invoice =
          known ??
          Invoice(id: _newId(), patientId: patientId ?? '', day: today);
      final finished = invoice.patientId.isEmpty
          ? const <BillableCare>[]
          : await _invoices.billableCare(_practiceId, invoice.patientId);
      if (isClosed) return;
      if (known == null) {
        // What was asked for is already on the invoice.
        final chosen = [
          for (final care in finished)
            if (planId == null || care.planId == planId) care,
        ];
        invoice = _withPlan(
          invoice.copyWith(lines: [for (final care in chosen) _lineOf(care)]),
          finished,
        );
      }
      emit(
        state.copyWith(
          status: InvoiceEditorStatus.editing,
          invoice: invoice,
          finished: finished,
          vatRateBp: profile.vatRateBp,
          isKnown: known != null,
        ),
      );
    } on Exception catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: InvoiceEditorStatus.missing,
          failure: () => StorageFailure('$error'),
        ),
      );
    }
  }

  InvoiceLine _lineOf(BillableCare care) => InvoiceLine(
    id: _newId(),
    label: care.line.label,
    unitPrice: care.line.unitPrice,
    tooth: care.line.tooth,
    serviceId: care.line.serviceId,
    treatmentItemId: care.line.treatmentItemId,
  );

  /// The plan of its lines, when they all come from the same one.
  static Invoice _withPlan(Invoice invoice, List<BillableCare> finished) {
    if (!invoice.lines.any((line) => line.treatmentItemId != null)) {
      return invoice.copyWith(planId: () => null);
    }
    final plans = {
      for (final care in finished)
        if (invoice.lines.any(
          (line) => line.treatmentItemId == care.line.treatmentItemId,
        ))
          care.planId,
    };
    // A draft opened again no longer finds its own treatments in the list.
    if (plans.isEmpty) return invoice;
    return invoice.copyWith(
      planId: () => plans.length == 1 ? plans.single : null,
    );
  }

  void _change(Invoice invoice) {
    if (state.status != InvoiceEditorStatus.editing) return;
    emit(state.copyWith(invoice: invoice, failure: () => null));
  }

  /// The treatments of another patient leave the invoice.
  Future<void> choosePatient(String patientId) async {
    final invoice = state.invoice;
    if (invoice == null || patientId == invoice.patientId) return;
    _change(
      invoice.copyWith(
        patientId: patientId,
        planId: () => null,
        lines: [
          for (final line in invoice.lines)
            if (line.treatmentItemId == null) line,
        ],
      ),
    );
    emit(state.copyWith(finished: const []));
    final finished = await _invoices.billableCare(_practiceId, patientId);
    if (isClosed || state.invoice?.patientId != patientId) return;
    emit(state.copyWith(finished: finished));
  }

  void setDay(DateTime day) => _change(state.invoice!.copyWith(day: day));

  void setNote(String note) => _change(state.invoice!.copyWith(note: note));

  void addFinished(BillableCare care) => _change(
    _withPlan(
      state.invoice!.copyWith(lines: [...state.invoice!.lines, _lineOf(care)]),
      state.finished,
    ),
  );

  /// Once more when the treatment is already there.
  void addService(CareService service) {
    final lines = state.invoice!.lines;
    final index = lines.indexWhere(
      (line) => line.serviceId == service.id && line.treatmentItemId == null,
    );
    if (index >= 0) {
      setQuantity(lines[index], lines[index].quantity + 1);
      return;
    }
    _change(
      state.invoice!.copyWith(
        lines: [
          ...lines,
          InvoiceLine(
            id: _newId(),
            label: service.name,
            unitPrice: service.price,
            serviceId: service.id,
          ),
        ],
      ),
    );
  }

  /// Zero removes the line.
  void setQuantity(InvoiceLine line, int quantity) {
    if (quantity > InvoiceLine.maxQuantity) return;
    _change(
      _withPlan(
        state.invoice!.copyWith(
          lines: [
            for (final other in state.invoice!.lines)
              if (other.id != line.id)
                other
              else if (quantity > 0)
                other.copyWith(quantity: quantity),
          ],
        ),
        state.finished,
      ),
    );
  }

  Future<void> save({required bool issue}) => _run(
    _invoices.save(_practiceId, state.invoice!, issue: issue),
    issue ? InvoiceEditorStatus.issued : InvoiceEditorStatus.left,
  );

  Future<void> delete() =>
      _run(_invoices.deleteDraft(state.invoice!.id), InvoiceEditorStatus.left);

  Future<void> _run(
    Future<Result<void>> action,
    InvoiceEditorStatus done,
  ) async {
    emit(
      state.copyWith(status: InvoiceEditorStatus.saving, failure: () => null),
    );
    final result = await action;
    if (isClosed) return;
    emit(switch (result) {
      Ok() => state.copyWith(status: done),
      Err(:final failure) => state.copyWith(
        status: InvoiceEditorStatus.editing,
        failure: () => failure,
      ),
    });
  }

  @override
  Future<void> close() {
    unawaited(_patients.cancel());
    unawaited(_services.cancel());
    return super.close();
  }
}
