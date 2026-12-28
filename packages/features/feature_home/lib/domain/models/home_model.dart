// @JsonKey on a freezed factory parameter is the documented way to map a
// JSON field name, but the analyzer only recognises the annotation on the
// generated field, not on the constructor parameter it is written on — a
// known freezed/json_serializable false positive.
// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';

part 'home_model.freezed.dart';
part 'home_model.g.dart';

@freezed
abstract class HomeModel with _$HomeModel {
  const factory HomeModel({
    @JsonKey(name: 'greeting') required String greeting,
    @JsonKey(name: 'unread_notifications_count') required int unreadNotificationsCount,
  }) = _HomeModel;

  factory HomeModel.fromJson(Map<String, dynamic> json) =>
      _$HomeModelFromJson(json);
}
