import 'package:json_annotation/json_annotation.dart';

part 'pagination.g.dart';

@JsonSerializable()
class Pagination {
  Pagination({
    this.page,
    this.items,
    this.totalPages,
    this.totalItems,
  });

  factory Pagination.fromJson(Map<String, dynamic> json) =>
      _$PaginationFromJson(json);
  final int? page;
  final int? items;
  @JsonKey(name: 'total_pages')
  final int? totalPages;
  @JsonKey(name: 'total_items')
  final int? totalItems;

  Map<String, dynamic> toJson() => _$PaginationToJson(this);
}
