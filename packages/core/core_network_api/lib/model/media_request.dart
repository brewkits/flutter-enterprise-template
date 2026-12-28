import 'package:json_annotation/json_annotation.dart';

part 'media_request.g.dart';

@JsonSerializable()
class DownloadUrlRequest {
  DownloadUrlRequest({required this.id});

  factory DownloadUrlRequest.fromJson(Map<String, dynamic> json) =>
      _$DownloadUrlRequestFromJson(json);
  final int id;

  Map<String, dynamic> toJson() => _$DownloadUrlRequestToJson(this);
}

@JsonSerializable()
class PresignedUrlRequest {
  PresignedUrlRequest({required this.items});

  factory PresignedUrlRequest.fromJson(Map<String, dynamic> json) =>
      _$PresignedUrlRequestFromJson(json);
  final List<PresignedUrlItem> items;

  Map<String, dynamic> toJson() => _$PresignedUrlRequestToJson(this);

  void resolveDuplicateFilenames() {
    final seen = <String>{};
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final dot = item.filename.lastIndexOf('.');
      final name = dot > 0 ? item.filename.substring(0, dot) : item.filename;
      final extension = dot > 0 ? item.filename.substring(dot) : '';
      var filename = item.filename;
      for (var n = i; !seen.add(filename); n++) {
        filename = '${name}_$n$extension';
      }
      if (filename != item.filename) {
        items[i] = PresignedUrlItem(filename: filename, purpose: item.purpose);
      }
    }
  }
}

@JsonSerializable()
class PresignedUrlItem {
  PresignedUrlItem({
    required this.filename,
    this.purpose,
  });

  factory PresignedUrlItem.fromJson(Map<String, dynamic> json) =>
      _$PresignedUrlItemFromJson(json);
  final String filename;

  /// What the file is for, as the backend names it (for example `avatar`).
  final String? purpose;

  Map<String, dynamic> toJson() => _$PresignedUrlItemToJson(this);
}
