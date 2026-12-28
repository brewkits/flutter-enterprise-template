/// A library-agnostic wrapper for network responses.
///
/// Ensures that [BaseRemoteDataSource] and its subclasses are not directly
/// coupled to 3rd-party types like `dio.Response`.
class NetworkResponse<T> {
  const NetworkResponse({
    required this.data,
    this.statusCode,
    this.statusMessage,
  });

  final T? data;
  final int? statusCode;
  final String? statusMessage;

  bool get isSuccess =>
      statusCode != null && statusCode! >= 200 && statusCode! < 300;
}
