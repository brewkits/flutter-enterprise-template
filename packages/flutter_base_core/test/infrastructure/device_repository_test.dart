import 'dart:convert';

import 'package:core_domain/storage/storage_key.dart';
import 'package:dio/dio.dart';
import 'package:flutter_base_core/infrastructure/notification/device_remote_data_source.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:flutter_base_core/logger/log_level.dart';
import 'package:flutter_base_core/logger/log_tree.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

class _Lines extends LogTree {
  final lines = <String>[];

  @override
  void log(LogLevel level, dynamic message,
      {DateTime? time, Object? error, StackTrace? stackTrace, String name = ''}) => lines.add('$message');
}

void main() {
  late InMemoryLocalStorage storage;
  late StubRestClient client;
  late DeviceRepository devices;
  var status = 200;

  setUp(() async {
    status = 200;
    storage = InMemoryLocalStorage();
    client = StubRestClient(
      (r) => Response(requestOptions: r, statusCode: status, data: {'data': {'id': 7, 'user_id': 3}}),
    );
    devices = await DeviceRepositoryImpl.create(DeviceRemoteDataSource(client), storage);
  });

  test('registers for the signed-in user, keeps the token out of the log, and unregisters', () async {
    final log = _Lines();
    Log.plant(log);
    addTearDown(() => Log.uproot(log));
    await storage.write(StorageKey.userInfo, jsonEncode({'id': 3}));
    await devices.registerDeviceToken('push-token');

    expect(jsonEncode(client.requests.single.data), contains('push-token'));
    expect(await devices.getStoredFCMToken(), 'push-token');
    expect(log.lines.join(), isNot(contains('push-token')));

    await devices.unregisterDeviceToken();
    expect(client.requests.last.method, 'DELETE');
    expect(client.requests.last.path, endsWith('/7'));
    expect(await devices.getStoredFCMToken(), isNull);
    await devices.unregisterDeviceToken();
    expect(client.requests, hasLength(2), reason: 'nothing left to unregister');
  });

  test('nobody signed in: nothing is sent', () async {
    await devices.registerDeviceToken('push-token');
    expect(client.requests, isEmpty);
  });

  test('a failed registration is reported; a failed removal never blocks a logout', () async {
    await storage.write(StorageKey.userInfo, jsonEncode({'id': 3}));
    status = 500;
    await expectLater(devices.registerDeviceToken('t'), throwsException);
    expect(await devices.getStoredFCMToken(), isNull);

    await storage.write(StorageKey.fcmTokenId, '7');
    await devices.unregisterDeviceToken();
  });
}
