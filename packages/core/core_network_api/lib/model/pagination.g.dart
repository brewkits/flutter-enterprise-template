// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pagination.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Pagination _$PaginationFromJson(Map<String, dynamic> json) => Pagination(
  page: (json['page'] as num?)?.toInt(),
  items: (json['items'] as num?)?.toInt(),
  totalPages: (json['total_pages'] as num?)?.toInt(),
  totalItems: (json['total_items'] as num?)?.toInt(),
);

Map<String, dynamic> _$PaginationToJson(Pagination instance) =>
    <String, dynamic>{
      'page': instance.page,
      'items': instance.items,
      'total_pages': instance.totalPages,
      'total_items': instance.totalItems,
    };
