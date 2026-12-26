import 'dart:async';

import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum BillingPeriod { today, week, month }

/// A payment with its invoice.
typedef PaymentEntry = ({Payment payment, Invoice invoice});

class BillingState extends Equatable {
  const BillingState({
    required this.today,
    this.all,
    this.profile = const BillingProfile(),
    this.shown,
    this.method,
    this.period = BillingPeriod.today,
    this.failed = false,
    this.failure,
  });

  final DateTime today;

  /// Null while the first reading is running. The latest first.
  final List<Invoice>? all;
  final BillingProfile profile;

  /// The only state listed, or null for all.
  final InvoiceState? shown;

  /// The only method listed, or null for all.
  final PaymentMethod? method;
  final BillingPeriod period;
  final bool failed;

  /// Of the last change.
  final Failure? failure;

  List<Invoice> get _all => all ?? const [];

  List<Invoice> get invoices => [
    for (final invoice in _all)
      if (shown == null || invoice.state == shown) invoice,
  ];

  Invoice? find(String? id) =>
      _all.where((invoice) => invoice.id == id).firstOrNull;

  /// The oldest first: they are the ones to ask for.
  List<Invoice> get open => [
    for (final invoice in _all.reversed)
      if (invoice.isOpen) invoice,
  ];

  Money get toCollect =>
      open.fold(Money.zero, (sum, invoice) => sum + invoice.due);

  List<Invoice> get issuedThisMonth => [
    for (final invoice in _all)
      if (invoice.isIssued &&
          invoice.day.year == today.year &&
          invoice.day.month == today.month)
        invoice,
  ];

  /// The latest first, without those refused.
  List<PaymentEntry> get payments => [
    for (final invoice in _all)
      for (final payment in invoice.payments)
        if (!payment.isRefused) (payment: payment, invoice: invoice),
  ]..sort((a, b) => b.payment.paidAt.compareTo(a.payment.paidAt));

  PaymentEntry? findPayment(String? id) =>
      payments.where((entry) => entry.payment.id == id).firstOrNull;

  List<PaymentEntry> paymentsOf(BillingPeriod period) => [
    for (final entry in payments)
      if (_isIn(entry.payment.paidAt.toLocal(), period)) entry,
  ];

  bool _isIn(DateTime at, BillingPeriod period) => switch (period) {
    BillingPeriod.today => Dates.isSameDay(at, today),
    BillingPeriod.week => _weekOf(at) == _weekOf(today),
    BillingPeriod.month => at.year == today.year && at.month == today.month,
  };

  /// Its Monday.
  static DateTime _weekOf(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day - (day.weekday - 1));

  BillingState copyWith({
    DateTime? today,
    List<Invoice>? all,
    BillingProfile? profile,
    InvoiceState? Function()? shown,
    PaymentMethod? Function()? method,
    BillingPeriod? period,
    bool? failed,
    Failure? Function()? failure,
  }) => BillingState(
    today: today ?? this.today,
    all: all ?? this.all,
    profile: profile ?? this.profile,
    shown: shown == null ? this.shown : shown(),
    method: method == null ? this.method : method(),
    period: period ?? this.period,
    failed: failed ?? this.failed,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => [
    today,
    all,
    profile,
    shown,
    method,
    period,
    failed,
    failure,
  ];
}

Money sumOf(Iterable<PaymentEntry> entries) =>
    entries.fold(Money.zero, (sum, entry) => sum + entry.payment.amount);

/// The invoices and payments of the practice.
class BillingCubit extends Cubit<BillingState> {
  BillingCubit(
    this._invoices, {
    required this._practiceId,
    required this._newId,
    required this._now,
  }) : super(BillingState(today: _now().toLocal())) {
    _all = _invoices
        .watchAll(_practiceId)
        .listen(
          (all) => emit(state.copyWith(all: all, today: _now().toLocal())),
          onError: (_) => emit(state.copyWith(failed: true)),
        );
    _profile = _invoices
        .watchProfile(_practiceId)
        .listen(
          (profile) => emit(state.copyWith(profile: profile)),
          onError: (_) => emit(state.copyWith(failed: true)),
        );
  }

  final InvoiceRepository _invoices;
  final String _practiceId;
  final String Function() _newId;
  final DateTime Function() _now;
  late final StreamSubscription<List<Invoice>> _all;
  late final StreamSubscription<BillingProfile> _profile;

  void show(InvoiceState? shown) => emit(state.copyWith(shown: () => shown));

  void showMethod(PaymentMethod? method) =>
      emit(state.copyWith(method: () => method));

  void showPeriod(BillingPeriod period) => emit(state.copyWith(period: period));

  /// The new payment, or null when it was not saved.
  Future<String?> pay(
    Invoice invoice,
    Money amount,
    PaymentMethod method, {
    String reference = '',
  }) async {
    final id = _newId();
    final saved = await _write(
      _invoices.pay(
        _practiceId,
        invoice.id,
        Payment(
          id: id,
          amount: amount,
          method: method,
          paidAt: _now(),
          reference: reference,
        ),
      ),
    );
    return saved ? id : null;
  }

  Future<bool> reverse(Payment payment) =>
      _write(_invoices.reverse(_practiceId, payment.id, id: _newId()));

  Future<bool> cancel(Invoice invoice, String reason) =>
      _write(_invoices.cancel(invoice.id, reason));

  Future<bool> _write(Future<Result<void>> action) async {
    final failure = switch (await action) {
      Ok() => null,
      Err(:final failure) => failure,
    };
    if (!isClosed) emit(state.copyWith(failure: () => failure));
    return failure == null;
  }

  @override
  Future<void> close() {
    unawaited(_all.cancel());
    unawaited(_profile.cancel());
    return super.close();
  }
}
