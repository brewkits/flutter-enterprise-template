import 'package:flutter_base_core/network/converter/date_time_converter.dart';
import 'package:json_annotation/json_annotation.dart';

part 'media.g.dart';

@JsonSerializable()
class Media {
  Media({
    this.id,
    this.url,
    this.s3Path,
    this.purpose,
    this.updatedAt,
  });

  factory Media.fromJson(Map<String, dynamic> json) => _$MediaFromJson(json);
  final int? id;

  final String? url;

  @JsonKey(name: 's3_path')
  final String? s3Path;

  /// What the file is for, as it was asked for in the upload.
  final String? purpose;

  @DateTimeConverter()
  @JsonKey(name: 'updated_at')
  final DateTime? updatedAt;

  Map<String, dynamic> toJson() => _$MediaToJson(this);
}
