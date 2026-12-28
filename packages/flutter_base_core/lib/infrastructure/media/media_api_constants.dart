/// API endpoints related to Media and File handling.
class MediaApiConstants {
  MediaApiConstants._();

  static const String newPresignedUrlPath = '/v1/media/new_presigned_url';

  static String downloadUrlPath(int id) => '/v1/media/$id/download_url';
}
