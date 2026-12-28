import 'package:flutter_base_core/infrastructure/notification/notification_api_constants.dart';
import 'package:flutter_base_core/network/base_remote_data_source.dart';
import 'package:flutter_base_core/network/model/notification_request.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class DeviceRemoteDataSource extends BaseRemoteDataSource {
  DeviceRemoteDataSource(super.restClient);

  /// Register FCM token with backend
  Future<FcmTokenResponse> registerFcmToken(
    RegisterDeviceRequest request,
  ) async {
    final response = await post(
      NotificationApiConstants.fcmTokensPath,
      data: request.toJson(),
    );
    return FcmTokenResponse.fromJson(
      response.data as Map<String, dynamic>? ?? {},
    );
  }

  /// Unregister FCM token from backend
  Future<void> unregisterFcmToken(int fcmTokenId) async {
    await delete(NotificationApiConstants.deleteFcmTokenPath(fcmTokenId));
  }
}
