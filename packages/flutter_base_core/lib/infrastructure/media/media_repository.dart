import 'dart:io';

import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/infrastructure/media/media.dart';
import 'package:flutter_base_core/infrastructure/media/media_remote_data_source.dart';
import 'package:flutter_base_core/network/base_repository.dart';
import 'package:flutter_base_core/network/model/media_request.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as path;

abstract class MediaRepository {
  /// Get presigned urls for multiple files
  /// Returns list of Media objects containing s3_path and url for each file
  Future<List<Media>> getPresignedUrls(PresignedUrlRequest request);

  /// Get presigned url for a single file
  Future<Media> getPresignedUrl(PresignedUrlRequest request);

  /// Uploads several files to S3, and returns the path and address of each.
  /// [purpose] tells the backend what they are for.
  Future<List<Media>> uploadFiles(
    List<File> files, {
    String? purpose,
    bool skipFileSizeValidation,
    int maxFileSizeValidation,
  });

  /// Upload a single file to S3
  /// Returns Media object containing s3_path and url for the uploaded file
  Future<Media> uploadFile(
    File file, {
    String? purpose,
    bool skipFileSizeValidation = false,
    int maxFileSizeValidation,
  });

  /// Get download URL for an S3 path
  ///
  /// [s3Path] - The S3 path (for example `avatars/1.png`)
  ///
  /// Returns its address on the CDN (`cloudFrontUrl`).
  Future<String> getImageUrl(String s3Path);

  Future<String?> getDownloadUrlByFileId(int fileId);
}

@LazySingleton(as: MediaRepository)
class MediaRepositoryImpl extends BaseRepository implements MediaRepository {
  MediaRepositoryImpl(this._mediaRemoteDataSource);
  final MediaRemoteDataSource _mediaRemoteDataSource;

  // Configuration constants
  static const int _maxFileSizeBytes = 10 * 1024 * 1024; // 10MB

  @override
  Future<String?> getDownloadUrlByFileId(int fileId) async {
    return _mediaRemoteDataSource.getDownloadUrl(
      DownloadUrlRequest(id: fileId),
    );
  }

  @override
  Future<String> getImageUrl(String s3Path) async {
    // Validate s3Path
    if (s3Path.isEmpty) {
      throw Exception('S3 path is empty');
    }

    // Build CloudFront URL from s3_path
    // Priority 1: Use appSetting.cloudFrontUrl from backend if available
    // Priority 2: Fallback to environment.cloudFrontUrl from flavor config
    final cloudFrontBaseUrl = (appSetting.cloudFrontUrl.isNotEmpty)
        ? appSetting.cloudFrontUrl
        : environment.cloudFrontUrl;

    if (cloudFrontBaseUrl.isEmpty) {
      Log.e('[MediaRepository] ❌ CloudFront URL is empty!');
      throw Exception('CloudFront URL is not configured');
    }

    // Ensure cloudFrontBaseUrl doesn't end with '/' and s3Path doesn't start with '/'
    final baseUrl = cloudFrontBaseUrl.endsWith('/')
        ? cloudFrontBaseUrl.substring(0, cloudFrontBaseUrl.length - 1)
        : cloudFrontBaseUrl;
    final pathWithoutLeadingSlash = s3Path.startsWith('/')
        ? s3Path.substring(1)
        : s3Path;

    final cloudFrontUrl = '$baseUrl/$pathWithoutLeadingSlash';

    return cloudFrontUrl;
  }

  @override
  Future<Media> getPresignedUrl(PresignedUrlRequest request) async {
    final presignedUrls = await _mediaRemoteDataSource.getPresignedUrls(
      request,
    );

    if (presignedUrls.isEmpty) {
      throw Exception('No presigned URL received from server');
    }

    return presignedUrls.first;
  }

  @override
  Future<List<Media>> getPresignedUrls(PresignedUrlRequest request) async {
    return _mediaRemoteDataSource.getPresignedUrls(request);
  }

  Future<void> _checkSize(File file, {required bool skip, required int max}) async {
    if (skip) return;
    if (await file.length() > max) {
      throw Exception('File size exceeds maximum allowed size of ${max ~/ (1024 * 1024)}MB');
    }
  }

  @override
  Future<Media> uploadFile(
    File file, {
    String? purpose,
    // false, as MediaRepository declares: these defaults are the ones that
    // apply, and `true` here meant the 10 MB limit was never checked.
    bool skipFileSizeValidation = false,
    int maxFileSizeValidation = _maxFileSizeBytes,
  }) async {
    await _checkSize(file, skip: skipFileSizeValidation, max: maxFileSizeValidation);

    // Step 1: Get presigned URL from backend
    final filename = path.basename(file.path);
    final request = PresignedUrlRequest(
      items: [
        PresignedUrlItem(
          filename: filename,
          purpose: purpose,
        ),
      ],
    );
    final presignedData = await getPresignedUrl(request);
    return _uploadFileToS3(
      file: file,
      presignedUrl: presignedData.url ?? '',
      purpose: purpose,
      s3Path: presignedData.s3Path ?? '',
    );
  }

  Future<Media> _uploadFileToS3({
    required File file,
    required String presignedUrl,
    required String s3Path,
    String? purpose,
  }) async {
    if (presignedUrl.isEmpty) {
      throw Exception('The server sent no upload URL for ${path.basename(file.path)}');
    }
    await _mediaRemoteDataSource.uploadToS3(
      file: file,
      presignedUrl: presignedUrl,
    );
    return Media(s3Path: s3Path, url: presignedUrl, purpose: purpose);
  }

  @override
  Future<List<Media>> uploadFiles(
    List<File> files, {
    String? purpose,
    // false, as MediaRepository declares: these defaults are the ones that
    // apply, and `true` here meant the 10 MB limit was never checked.
    bool skipFileSizeValidation = false,
    int maxFileSizeValidation = _maxFileSizeBytes,
  }) async {
    // Every file is checked before anything is sent.
    for (final file in files) {
      await _checkSize(file, skip: skipFileSizeValidation, max: maxFileSizeValidation);
    }
    final presignedUrlItems = <PresignedUrlItem>[];
    for (final file in files) {
      final filename = path.basename(file.path);
      presignedUrlItems.add(
        PresignedUrlItem(
          filename: filename,
          purpose: purpose,
        ),
      );
    }
    final request = PresignedUrlRequest(items: presignedUrlItems);
    request.resolveDuplicateFilenames();
    final presignedData = await getPresignedUrls(request);
    if (presignedData.length != files.length) {
      throw Exception(
        'Expected ${files.length} upload URLs from the server, got ${presignedData.length}',
      );
    }

    final uploadedMedia = <Media>[];
    for (var i = 0; i < files.length; i++) {
      final media = await _uploadFileToS3(
        file: files[i],
        presignedUrl: presignedData[i].url ?? '',
        purpose: purpose,
        s3Path: presignedData[i].s3Path ?? '',
      );
      uploadedMedia.add(media);
    }

    return uploadedMedia;
  }
}
