import 'dart:async';
import 'dart:io';

import 'package:core_network/token_refresh_lease.dart';
import 'package:core_storage/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Two connections to one file, as the app and the background isolate have.
void main() {
  late Directory dir;
  late LocalDatabase app;
  late LocalDatabase background;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('lease');
    app = LocalDatabase.forTesting(NativeDatabase.createInBackground(File('${dir.path}/db.sqlite')));
    await app.customSelect('SELECT 1').get();
    background = LocalDatabase.forTesting(NativeDatabase.createInBackground(File('${dir.path}/db.sqlite')));
  });

  tearDown(() async {
    await app.close();
    await background.close();
    dir.deleteSync(recursive: true);
  });

  TokenRefreshLease lease(LocalDatabase db, {int ms = 600}) => TokenRefreshLease(
    db,
    duration: Duration(milliseconds: ms),
    maxWait: const Duration(milliseconds: 1500),
    pollInterval: const Duration(milliseconds: 10),
  );

  test('a second holder waits until the first releases', () async {
    final release = await lease(app).acquire();
    var got = false;
    final second = lease(background).acquire().then((r) {
      got = true;
      return r;
    });
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(got, isFalse);

    await release();
    await (await second)();
    expect(got, isTrue);
  });

  test('a held lease is renewed, and a waiter gives up after maxWait', () async {
    final release = await lease(app).acquire(); // renewed past its 600 ms
    await expectLater(lease(background).acquire(), throwsA(isA<TimeoutException>()));
    await release();
  });

  test('a lease left by a killed app runs out', () async {
    await app.customStatement(
      "INSERT INTO isolate_leases (name, owner, expires_at) VALUES ('token_refresh', 'dead', "
      '${DateTime.now().millisecondsSinceEpoch + 200})',
    );
    final release = await lease(background).acquire();
    await release();
    expect(await app.select(app.isolateLeases).get(), isEmpty);
  });

  test('a lease from before the clock was moved back does not block for hours', () async {
    await app.customStatement(
      "INSERT INTO isolate_leases (name, owner, expires_at) VALUES ('token_refresh', 'dead', "
      '${DateTime.now().add(const Duration(hours: 5)).millisecondsSinceEpoch})',
    );
    await (await lease(background).acquire())();
  });

  test('without a usable database the refresh goes ahead', () async {
    final broken = LocalDatabase.forTesting(NativeDatabase.memory());
    await broken.customStatement('DROP TABLE isolate_leases');
    addTearDown(broken.close);
    await (await lease(broken).acquire())();
  });
}
