import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:flutter_base_core/utils/log_util.dart';

/// Defines specific error types that can occur during the download process.
/// This allows the UI to display localized and specific error messages.
enum DownloadErrorType {
  none,
  permissionDenied,
  expiredOrNotFound, // HTTP 403, 404
  serverError, // HTTP 500+
  invalidResponse, // HTTP 400, 401
  emptyFile, // Downloaded bytes are empty
  connectionTimeout,
  networkError,
  unknown,
}

/// Encapsulates the result of a download operation.
///
/// If [isSuccess] is true, [savedPath] contains the location of the downloaded file.
/// If [isSuccess] is false, [errorType] indicates the cause of failure.
class DownloadResult {
  DownloadResult.success(this.savedPath, {this.bytes})
    : isSuccess = true,
      errorType = DownloadErrorType.none,
      statusCode = 200;

  DownloadResult.failure(this.errorType, {this.statusCode})
    : isSuccess = false,
      savedPath = null,
      bytes = null;
  final bool isSuccess;
  final DownloadErrorType errorType;
  final String? savedPath;
  final List<int>? bytes;
  final int? statusCode;
}

/// A controller responsible for handling file download logic, permission requests,
/// and file saving. It is designed to be decoupled from the UI.
class DownloadController extends ChangeNotifier {
  /// [restClient] defaults to the app's. It is looked up as [IRestClient],
  /// the type DI registers it under: the concrete RestClient lookup this
  /// used to do failed, so the controller could not be created at all.
  DownloadController({IRestClient? restClient})
    : _restClient = restClient ?? di.get<IRestClient>();

  final IRestClient _restClient;

  bool _isDownloading = false;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// A page may dispose the controller while a download is still running.
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// The last path segment, without separators or `..`: a name taken from
  /// a URL or a server header cannot place the file outside the directory.
  static String _safeFileName(String filename) {
    final name = filename.split(RegExp(r'[/\\]')).last.trim();
    if (name.isEmpty || name == '.' || name == '..') return 'download';
    return name;
  }

  /// Indicates whether a download is currently in progress.
  /// The UI should use this to show a loading indicator.
  bool get isDownloading => _isDownloading;

  /// Generates a unique file path to avoid overwriting existing files.
  ///
  /// If `filename.pdf` exists, it tries `filename (1).pdf`, `filename (2).pdf`, etc.
  /// If the loop exceeds 1000 attempts, it appends a timestamp.
  String _generateUniquePath(String directoryPath, String filename) {
    final originalPath = '$directoryPath/$filename';
    if (!File(originalPath).existsSync()) return originalPath;

    final lastDotIndex = filename.lastIndexOf('.');
    final baseName = lastDotIndex > 0
        ? filename.substring(0, lastDotIndex)
        : filename;
    final extension = lastDotIndex > 0 ? filename.substring(lastDotIndex) : '';

    var suffix = 1;
    while (true) {
      final newPath = '$directoryPath/$baseName ($suffix)$extension';
      if (!File(newPath).existsSync()) return newPath;

      suffix++;
      // Safety break to prevent infinite loops
      if (suffix > 1000) {
        return '$directoryPath/${baseName}_${DateTime.now().millisecondsSinceEpoch}$extension';
      }
    }
  }

  /// Executes the file download process.
  ///
  /// - [url]: The direct download link (e.g., presigned S3 URL).
  /// - [filename]: The desired name of the file (optional if returnBytes is true).
  /// - [saveDirectory]: The local directory path where the file should be saved (optional if returnBytes is true).
  /// - [returnBytes]: If true, returns bytes instead of saving to disk (for iOS FilePicker.saveFile).
  ///
  /// Returns a [DownloadResult] indicating success or specific failure reason.
  Future<DownloadResult> downloadFile({
    required String url,
    String? filename,
    String? saveDirectory,
    bool returnBytes = false,
  }) async {
    // Validate required params before touching the network to avoid a null
    // crash at `saveDirectory!` / `filename!` deep in the success path.
    if (!returnBytes && (saveDirectory == null || filename == null)) {
      assert(
        false,
        'downloadFile: saveDirectory and filename are required when returnBytes=false',
      );
      return DownloadResult.failure(DownloadErrorType.unknown);
    }

    if (_isDownloading) {
      return DownloadResult.failure(DownloadErrorType.unknown);
    }

    _isDownloading = true;
    _notify(); // Notify UI to show loading state

    try {
      final dio = _restClient.getDioForDownload();
      final response = await dio.get<List<int>>(
        url,
        options: Options(
          followRedirects: true,
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      final statusCode = response.statusCode;

      // Handle errors based on HTTP status codes
      if (statusCode == null || statusCode < 200 || statusCode >= 300) {
        return DownloadResult.failure(
          _mapStatusToError(statusCode),
          statusCode: statusCode,
        );
      }

      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        return DownloadResult.failure(DownloadErrorType.emptyFile);
      }

      // If returnBytes is true, return bytes directly
      if (returnBytes) {
        return DownloadResult.success(null, bytes: bytes);
      }

      // Save file to disk
      final filePath = _generateUniquePath(saveDirectory!, _safeFileName(filename!));
      final file = File(filePath);
      await file.writeAsBytes(bytes);

      return DownloadResult.success(filePath);
    } on DioException catch (e) {
      Log.e('Dio error downloading file', error: e);
      return DownloadResult.failure(
        _mapDioError(e),
        statusCode: e.response?.statusCode,
      );
    } on Exception catch (e) {
      Log.e('Error downloading file', error: e);
      return DownloadResult.failure(DownloadErrorType.unknown);
    } finally {
      _isDownloading = false;
      _notify(); // Notify UI to hide loading state
    }
  }

  /// Maps HTTP status codes to specific [DownloadErrorType].
  DownloadErrorType _mapStatusToError(int? statusCode) {
    if (statusCode == null) return DownloadErrorType.unknown;
    if (statusCode == 403 || statusCode == 404) {
      return DownloadErrorType.expiredOrNotFound;
    }
    if (statusCode >= 500) return DownloadErrorType.serverError;
    if (statusCode == 400 || statusCode == 401) {
      return DownloadErrorType.invalidResponse;
    }
    return DownloadErrorType.unknown;
  }

  /// Maps Dio exceptions to specific [DownloadErrorType].
  DownloadErrorType _mapDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return DownloadErrorType.connectionTimeout;
      case DioExceptionType.connectionError:
        return DownloadErrorType.networkError;
      default:
        return e.response != null
            ? _mapStatusToError(e.response!.statusCode)
            : DownloadErrorType.unknown;
    }
  }
}
