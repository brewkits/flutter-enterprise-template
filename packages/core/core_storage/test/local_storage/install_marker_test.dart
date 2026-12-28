import 'dart:io';

import 'package:core_storage/local_storage/install_marker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Regression (M16): iOS keychain items survive an uninstall, so a reinstall
/// started already signed in with the previous install's tokens.
void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('install_marker'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('fresh install (empty support dir) → wipe, then not again', () async {
    final marker = InstallMarker(dir);
    expect(await marker.isFreshInstall(), isTrue);
    await marker.markInstalled();
    expect(await marker.isFreshInstall(), isFalse);
  });

  test('update from a version without the marker keeps the session', () async {
    File(
      p.join(dir.path, InstallMarker.databaseFileName),
    ).writeAsStringSync('x');
    final marker = InstallMarker(dir);
    expect(await marker.isFreshInstall(), isFalse);
    expect(
      File(p.join(dir.path, InstallMarker.markerFileName)).existsSync(),
      isTrue,
      reason: 'the update writes the marker so a later reinstall is detected',
    );
  });

  test('support dir missing entirely counts as a fresh install', () async {
    final missing = Directory(p.join(dir.path, 'not-created'));
    final marker = InstallMarker(missing);
    expect(await marker.isFreshInstall(), isTrue);
    await marker.markInstalled();
    expect(await marker.isFreshInstall(), isFalse);
  });

  test('database file name matches AppDatabase', () {
    final source = File(
      'lib/database/app_database.dart',
    ).readAsStringSync();
    expect(source, contains("'${InstallMarker.databaseFileName}'"));
  });
}
