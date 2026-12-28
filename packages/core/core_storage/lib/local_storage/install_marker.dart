import 'dart:io';

import 'package:path/path.dart' as p;

/// Detects a fresh install (or a reinstall) so stale keychain items can be
/// removed.
///
/// On iOS, keychain items survive uninstalling the app. After a reinstall the
/// keychain still holds the previous install's access token, refresh token,
/// cached user and database key, so the new install starts already "logged
/// in" as whoever used the device before. Files in Application Support, on the
/// other hand, are deleted with the app, so a marker file there tells a new
/// install apart from a running one.
///
/// An app UPDATE keeps Application Support, so existing users are not logged
/// out: when the marker is missing but the encrypted database from the
/// earlier version is still there, this is an update and nothing is wiped.
class InstallMarker {
  InstallMarker(this.directory);

  /// The app's Application Support directory.
  final Directory directory;

  static const markerFileName = '.install_marker';

  /// Must match the database file name in `app_database.dart`.
  static const databaseFileName = 'db.sqlite';

  File get _marker => File(p.join(directory.path, markerFileName));

  /// Returns true when secure storage holds data from an earlier install and
  /// must be wiped. Call [markInstalled] after wiping.
  Future<bool> isFreshInstall() async {
    if (_marker.existsSync()) return false;
    final hasEarlierData = File(
      p.join(directory.path, databaseFileName),
    ).existsSync();
    if (hasEarlierData) {
      // App update from a version without the marker: keep the session.
      await markInstalled();
      return false;
    }
    return true;
  }

  Future<void> markInstalled() async {
    await directory.create(recursive: true);
    await _marker.writeAsString(DateTime.now().toUtc().toIso8601String());
  }
}
