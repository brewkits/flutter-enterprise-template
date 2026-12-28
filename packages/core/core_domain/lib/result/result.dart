import 'package:core_domain/result/app_failure.dart';
import 'package:equatable/equatable.dart';

/// Represents the outcome of an operation that can either succeed or fail.
///
/// Unlike throwing exceptions across boundaries, [Result] makes the failure
/// path **explicit in the return type**, forcing callers to handle both cases
/// at compile time.
///
/// ```dart
/// // Repository returns Result — no try/catch needed in caller
/// final result = await authRepo.login(email, password);
/// result.when(
///   success: (user) => emit(DataState.success(user)),
///   failure: (error) => emit(DataState.error(error.toErrorMessage())),
/// );
/// ```
sealed class Result<T> extends Equatable {
  const Result();

  const factory Result.success(T data) = Success<T>;
  const factory Result.failure(AppFailure failure) = Failure<T>;

  /// Pattern-match both cases. Preferred over if/is checks.
  R when<R>({
    required R Function(T data) success,
    required R Function(AppFailure failure) failure,
  });

  /// Returns the data if [Success], throws [StateError] otherwise.
  /// Use only when failure has been ruled out by prior logic.
  T getOrThrow();

  /// Returns the data if [Success], or [fallback] if [Failure].
  T getOrElse(T Function(AppFailure failure) fallback);

  /// True if this is a [Success].
  bool get isSuccess;

  /// True if this is a [Failure].
  bool get isFailure;

  /// Transforms the success value. Failures pass through unchanged.
  Result<R> map<R>(R Function(T data) transform);

  /// Chains another Result-returning operation. Failures short-circuit.
  Future<Result<R>> flatMap<R>(Future<Result<R>> Function(T data) transform);
}

final class Success<T> extends Result<T> {
  const Success(this.data);
  final T data;

  @override
  R when<R>({
    required R Function(T data) success,
    required R Function(AppFailure failure) failure,
  }) {
    return success(data);
  }

  @override
  T getOrThrow() => data;

  @override
  T getOrElse(T Function(AppFailure failure) fallback) => data;

  @override
  bool get isSuccess => true;

  @override
  bool get isFailure => false;

  @override
  Result<R> map<R>(R Function(T data) transform) {
    return Result.success(transform(data));
  }

  @override
  Future<Result<R>> flatMap<R>(Future<Result<R>> Function(T data) transform) {
    return transform(data);
  }

  @override
  List<Object?> get props => [data];
}

final class Failure<T> extends Result<T> {
  const Failure(this.failure);
  final AppFailure failure;

  @override
  R when<R>({
    required R Function(T data) success,
    required R Function(AppFailure failureCB) failure,
  }) {
    return failure(this.failure);
  }

  @override
  T getOrThrow() {
    throw StateError('Cannot getOrThrow on a Failure: $failure');
  }

  @override
  T getOrElse(T Function(AppFailure failure) fallback) {
    return fallback(failure);
  }

  @override
  bool get isSuccess => false;

  @override
  bool get isFailure => true;

  @override
  Result<R> map<R>(R Function(T data) transform) {
    return Result.failure(failure);
  }

  @override
  Future<Result<R>> flatMap<R>(Future<Result<R>> Function(T data) transform) async {
    return Result.failure(failure);
  }

  @override
  List<Object?> get props => [failure];
}
