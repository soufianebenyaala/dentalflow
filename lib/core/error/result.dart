import 'package:dentalflow/core/error/failure.dart';

/// Outcome of an operation that can fail. Repositories return this instead of
/// throwing, and `switch` makes the compiler check that both cases are handled.
sealed class Result<T> {
  const Result();

  bool get isOk => this is Ok<T>;

  T? get valueOrNull => switch (this) {
    Ok(:final value) => value,
    Err() => null,
  };

  Failure? get failureOrNull => switch (this) {
    Ok() => null,
    Err(:final failure) => failure,
  };

  Result<R> map<R>(R Function(T value) convert) => switch (this) {
    Ok(:final value) => Ok(convert(value)),
    Err(:final failure) => Err(failure),
  };

  Future<Result<R>> then<R>(Future<Result<R>> Function(T value) next) async =>
      switch (this) {
        Ok(:final value) => await next(value),
        Err(:final failure) => Err(failure),
      };
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);

  final T value;
}

final class Err<T> extends Result<T> {
  const Err(this.failure);

  final Failure failure;
}
