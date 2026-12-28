import 'dart:convert';
import 'package:flutter_base_core/infrastructure/notification/device_remote_data_source.dart';
import 'package:flutter_base_core/network/base_repository.dart';
import 'package:flutter_base_core/network/model/notification_request.dart';
import 'package:flutter_base_core/storage/local_storage/local_storage.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';

abstract class DeviceRepository {
  Future<void> registerDeviceToken(String fcmToken);
  Future<void> unregisterDeviceToken();
  Future<String?> getStoredFCMToken();
}

@preResolve
@Singleton(as: DeviceRepository)
class DeviceRepositoryImpl extends BaseRepository implements DeviceRepository {
  DeviceRepositoryImpl(this._deviceRemoteDataSource, this._localStorage);

  final DeviceRemoteDataSource _deviceRemoteDataSource;
  final LocalStorage _localStorage;

  @factoryMethod
  static Future<DeviceRepository> create(
    DeviceRemoteDataSource dataSource,
    LocalStorage localStorage,
  ) async {
    return DeviceRepositoryImpl(dataSource, localStorage);
  }

  @override
  Future<void> registerDeviceToken(String fcmToken) async {
    try {
      // Get current user
      final userJson = await _localStorage.getUser();
      if (userJson == null) {
        Log.d('No user found, skipping FCM token registration');
        return;
      }
      final userMap = jsonDecode(userJson) as Map<String, dynamic>;
      final userId = userMap['id'] as int? ?? 0;

      // Create request with user ID and FCM token
      final request = RegisterDeviceRequest.create(
        userId: userId.toString(),
        fcmToken: fcmToken,
      );

      // Send to backend
      final response = await _deviceRemoteDataSource.registerFcmToken(request);

      // Store FCM token and ID locally for future reference
      await _localStorage.setFCMToken(fcmToken);
      await _localStorage.setFCMTokenId(response.id);

      Log.d(
        // Never the token: whoever has it can send pushes to this device.
        'FCM token registered (ID: ${response.id})',
      );
    } on Exception catch (e, stack) {
      Log.e('Failed to register FCM token', error: e, stackTrace: stack);
      rethrow;
    }
  }

  @override
  Future<void> unregisterDeviceToken() async {
    try {
      final fcmTokenId = await _localStorage.getFCMTokenId();
      if (fcmTokenId != null) {
        await _deviceRemoteDataSource.unregisterFcmToken(int.parse(fcmTokenId));
        await _localStorage.removeFCMToken();
        await _localStorage.removeFCMTokenId();
        Log.d('FCM token unregistered successfully (ID: $fcmTokenId)');
      } else {
        Log.d('No FCM token ID found, skipping unregistration');
      }
    } on Exception catch (e, stack) {
      Log.e('Failed to unregister FCM token', error: e, stackTrace: stack);
    }
  }

  @override
  Future<String?> getStoredFCMToken() async {
    return _localStorage.getFCMToken();
  }
}
