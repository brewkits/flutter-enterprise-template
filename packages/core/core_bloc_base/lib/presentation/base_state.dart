import 'package:core_error/error_message.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'base_state.freezed.dart';

/// A standardized state container for data-driven UI components.
///
/// Encapsulates the typical lifecycle of an asynchronous operation:
/// [initial] -> [loading] -> [success]/[error]/[empty].
///
/// Use [empty] specifically when a request completes successfully but yields no results.
/// This allows the UI to explicitly differentiate between "data is still a list of zero items"
/// and "we should show an empty-state illustration."
@freezed
class DataState<T> with _$DataState<T> {
  const factory DataState.initial() = _Initial;
  const factory DataState.loading() = _Loading;
  const factory DataState.success(T data) = _Success;
  const factory DataState.error(ErrorMessage error) = _Error;

  /// Represents a successful request with zero results.
  /// Decoupling 'empty' from 'success' simplifies UI logic for showing placeholder states.
  const factory DataState.empty() = _Empty;
}
