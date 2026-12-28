import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_base_core/infrastructure/media/media.dart';
import 'package:flutter_base_core/infrastructure/media/media_api_constants.dart';
import 'package:flutter_base_core/network/base_remote_data_source.dart';
import 'package:flutter_base_core/network/model/media_request.dart';
import 'package:injectable/injectable.dart';
import 'package:mime/mime.dart';

@lazySingleton
class MediaRemoteDataSource extends BaseRemoteDataSource {
  MediaRemoteDataSource(super.restClient);

  // Configuration constants for S3 upload
  static const Duration _connectionTimeout = Duration(seconds: 30);
  static const Duration _uploadTimeout = Duration(minutes: 5);

  Future<List<Media>> getPresignedUrls(PresignedUrlRequest request) async {
    final result = await post(
      MediaApiConstants.newPresignedUrlPath,
      data: request.toJson(),
    );
    final dataList = result.data as List<dynamic>;
    return dataList
        .map((item) => Media.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<String?> getDownloadUrl(DownloadUrlRequest request) async {
    final result = await get(MediaApiConstants.downloadUrlPath(request.id));
    final data = result.data as Map<String, dynamic>;
    if (data.containsKey('url')) {
      return data['url'] as String;
    } else {
      return null;
    }
  }

  /// Upload file to S3 using presigned URL
  /// This bypasses the normal API flow and uploads directly to S3
  ///
  /// Throws:
  /// - [Exception] with descriptive message on failure
  Future<void> uploadToS3({
    required File file,
    required String presignedUrl,
  }) async {
    try {
      final fileBytes = await file.readAsBytes();
      final contentType = _getContentType(file.path);

      // Create dedicated Dio instance for S3 upload (not using RestClient)
      final dio = Dio(
        BaseOptions(
          connectTimeout: _connectionTimeout,
          sendTimeout: _uploadTimeout,
          receiveTimeout: _uploadTimeout,
        ),
      );

      await dio.put(
        presignedUrl,
        data: fileBytes,
        options: Options(
          headers: {
            'Content-Type': contentType,
            'Content-Length': fileBytes.length,
          },
        ),
      );
    } on DioException catch (e) {
      // Handle Dio-specific errors with better messages
      if (e.type == DioExceptionType.connectionTimeout) {
        throw Exception('Connection timeout while uploading to S3');
      } else if (e.type == DioExceptionType.sendTimeout) {
        throw Exception('Upload timeout - file too large or network too slow');
      } else if (e.type == DioExceptionType.connectionError) {
        throw Exception('Network connection error during upload');
      } else if (e.response != null) {
        final statusCode = e.response!.statusCode;
        throw Exception('S3 upload failed with status $statusCode');
      } else {
        throw Exception('Upload failed: ${e.message}');
      }
    } on FileSystemException catch (e) {
      throw Exception('Cannot read file: ${e.message}');
    } on Exception catch (e) {
      throw Exception('Upload failed: $e');
    }
  }

  /// Get content type based on file extension
  String _getContentType(String filePath) {
    final mimeType = lookupMimeType(filePath);
    return mimeType ?? 'application/octet-stream';
  }
}
