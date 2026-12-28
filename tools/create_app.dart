#!/usr/bin/env dart

// ignore_for_file: avoid_print
/// Creates an app on flutter_base that builds and runs: the Dart package from
/// `tools/bricks/app`, and Android and iOS folders with what the base needs.
///
///   dart run tools/create_app.dart --name my_app --org com.example
///
/// For an app in another repository, or one that has its folders already,
/// apply only the native part, after `flutter create`:
///
///   dart run tools/create_app.dart --native /path/to/app
///
/// Options:
///   --name     snake_case app name
///   --org      reverse domain for the application and bundle ids
///   --dir      where the app goes (default `apps`)
///   --native   only prepare the android/ and ios/ folders of this app
///
/// Each change is made once, so running `--native` again is safe. It stops
/// when a file of the Flutter template no longer looks as expected instead
/// of leaving a half-prepared app.
library;

import 'dart:io';

import 'create_feature.dart' show addToWorkspace, isValidFeatureName, renderBrick;

/// As in the platform table of the README; `check:scaffold` builds with them.
const _compileSdk = 37;
const _minSdk = 26;
const _iosTarget = '15.6';

Future<void> main(List<String> args) async {
  final options = _parse(args);
  final root = Directory.current;
  // Its native files are the plainest working copy of what an app needs.
  final sample = Directory('${root.path}/examples/demo_app');
  if (!sample.existsSync()) _fail('run this from the repository root');

  final native = options['native'];
  if (native != null) {
    prepareNative(Directory(native), sample);
    print('✅ $native/android and ios are ready for the base.');
    return;
  }

  final name = options['name'];
  final org = options['org'];
  if (name == null || !isValidFeatureName(name)) _fail('--name must be snake_case, e.g. my_app');
  if (org == null || !RegExp(r'^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$').hasMatch(org)) {
    _fail('--org must be a reverse domain, e.g. com.example');
  }
  final parent = options['dir'] ?? 'apps';
  final appPath = '$parent/$name';
  final app = Directory('${root.path}/$appPath');
  if (app.existsSync()) _fail('$appPath already exists');

  renderBrick(Directory('${root.path}/tools/bricks/app/__brick__'), Directory('${root.path}/$parent'), name);
  final pubspec = File('${root.path}/pubspec.yaml');
  pubspec.writeAsStringSync(addToWorkspace(pubspec.readAsStringSync(), appPath));
  print('Created $appPath and added it to the workspace');

  await _run('flutter', ['create', '--no-pub', '--platforms=android,ios', '--org', org, '--project-name', name, '.'], app);
  // The template's test is for its counter app, and its lint rules would
  // replace the workspace's.
  for (final path in ['test/widget_test.dart', 'analysis_options.yaml', 'pubspec.lock']) {
    final file = File('${app.path}/$path');
    if (file.existsSync()) file.deleteSync();
  }
  prepareNative(app, sample);
  await _run('dart', ['pub', 'get'], root);

  print('''

✅ $appPath is ready.
   Run it:        cd $appPath && flutter run
   Add a feature: dart run tools/create_feature.dart --name orders --app $appPath
   What next:     doc/guides/new_app_on_base.md''');
}

/// Changes a fresh `flutter create` project so that an app on the base
/// builds, and has the native side the base's Dart code calls.
void prepareNative(Directory app, Directory sample) {
  final android = Directory('${app.path}/android/app');
  final ios = Directory('${app.path}/ios');
  if (!android.existsSync() || !ios.existsSync()) {
    _fail('${app.path} has no android/ and ios/ folders: run `flutter create --platforms=android,ios .` in it first');
  }

  _edit(File('${android.path}/build.gradle.kts'), [
    // permission_handler_android compiles against an android-37 permission.
    ('compileSdk = $_compileSdk', 'compileSdk = flutter.compileSdkVersion', 'compileSdk = $_compileSdk'),
    // native_workmanager (background sync) needs 26.
    ('minSdk = $_minSdk', 'minSdk = flutter.minSdkVersion', 'minSdk = $_minSdk'),
    (
      'isCoreLibraryDesugaringEnabled',
      'compileOptions {\n',
      'compileOptions {\n        // For flutter_local_notifications.\n        isCoreLibraryDesugaringEnabled = true\n',
    ),
    (
      'coreLibraryDesugaring(',
      'flutter {\n    source = "../.."\n}\n',
      'flutter {\n    source = "../.."\n}\n\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")\n}\n',
    ),
  ]);

  _edit(File('${android.path}/src/main/AndroidManifest.xml'), [
    (
      'android.permission.INTERNET',
      '    <application\n',
      '    <uses-permission android:name="android.permission.INTERNET" />\n'
          '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />\n'
          '    <application\n',
    ),
    (
      'android:dataExtractionRules',
      r'        android:name="${applicationName}"' '\n',
      r'        android:name="${applicationName}"'
          '\n'
          '        android:allowBackup="false"\n'
          '        android:dataExtractionRules="@xml/data_extraction_rules"\n',
    ),
    (
      'flutter_deeplinking_enabled',
      '        </activity>\n',
      '            <!-- Off: links go through DeepLinkPolicy in the base. -->\n'
          '            <meta-data android:name="flutter_deeplinking_enabled" android:value="false" />\n'
          '        </activity>\n',
    ),
  ]);
  const rules = 'android/app/src/main/res/xml/data_extraction_rules.xml';
  File('${app.path}/$rules')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(File('${sample.path}/$rules').readAsStringSync());

  // A FragmentActivity for biometrics, and the screen protection channel.
  final activity = _only(Directory('${android.path}/src/main/kotlin'), 'MainActivity.kt');
  if (!activity.readAsStringSync().contains('FlutterFragmentActivity')) {
    final package = RegExp(r'^package .*$', multiLine: true).firstMatch(activity.readAsStringSync())![0]!;
    final source = _only(Directory('${sample.path}/android/app/src/main/kotlin'), 'MainActivity.kt')
        .readAsStringSync()
        .replaceFirst(RegExp(r'^package .*$', multiLine: true), package)
        .replaceFirst(
          RegExp(r'// The same native side[\s\S]*?(?=class MainActivity)'),
          '// A FragmentActivity for local_auth, and the channel of ScreenProtector.\n',
        );
    activity.writeAsStringSync(source);
  }

  final scene = File('${ios.path}/Runner/SceneDelegate.swift');
  if (!scene.readAsStringSync().contains('screen_protection')) {
    scene.writeAsStringSync(
      File('${sample.path}/ios/Runner/SceneDelegate.swift').readAsStringSync().replaceFirst(
        RegExp(r"/// The same as apps/flutter_base_app's[\s\S]*?///\n"),
        '',
      ),
    );
  }

  final podfile = File('${ios.path}/Podfile');
  if (!podfile.existsSync()) podfile.writeAsStringSync(File('${sample.path}/ios/Podfile').readAsStringSync());
  _edit(podfile, [
    ("\nplatform :ios, '", "# platform :ios, '13.0'", "platform :ios, '$_iosTarget'"),
    (
      "['IPHONEOS_DEPLOYMENT_TARGET']",
      '    flutter_additional_ios_build_settings(target)\n',
      '    flutter_additional_ios_build_settings(target)\n'
          '    target.build_configurations.each do |config|\n'
          "      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '$_iosTarget'\n"
          '    end\n',
    ),
  ]);
  final project = File('${ios.path}/Runner.xcodeproj/project.pbxproj');
  project.writeAsStringSync(
    project.readAsStringSync().replaceAll('IPHONEOS_DEPLOYMENT_TARGET = 13.0;', 'IPHONEOS_DEPLOYMENT_TARGET = $_iosTarget;'),
  );

  _edit(File('${ios.path}/Runner/Info.plist'), [
    (
      'BGTaskSchedulerPermittedIdentifiers',
      '<dict>\n',
      '<dict>\n'
          '\t<key>BGTaskSchedulerPermittedIdentifiers</key>\n'
          '\t<array>\n'
          '\t\t<string>dev.brewkits.native_workmanager.refresh</string>\n'
          '\t\t<string>dev.brewkits.native_workmanager.task</string>\n'
          '\t</array>\n'
          '\t<key>UIBackgroundModes</key>\n'
          '\t<array>\n'
          '\t\t<string>fetch</string>\n'
          '\t\t<string>processing</string>\n'
          '\t</array>\n',
    ),
    // Off: links go through DeepLinkPolicy in the base.
    ('FlutterDeepLinkingEnabled', '<dict>\n', '<dict>\n\t<key>FlutterDeepLinkingEnabled</key>\n\t<false/>\n'),
    (
      'NSFaceIDUsageDescription',
      '<dict>\n',
      '<dict>\n\t<key>NSFaceIDUsageDescription</key>\n\t<string>Face ID signs you in.</string>\n',
    ),
  ]);
}

/// Applies each (marker, from, to): skipped when [marker] is there already,
/// and an error when [from] is not.
void _edit(File file, List<(String, String, String)> changes) {
  var text = file.readAsStringSync();
  for (final (marker, from, to) in changes) {
    if (text.contains(marker)) continue;
    if (!text.contains(from)) {
      _fail('${file.path} does not contain "${from.trim()}". Set it by hand: ${to.trim()}');
    }
    text = text.replaceFirst(from, to);
  }
  file.writeAsStringSync(text);
}

File _only(Directory dir, String name) => dir
    .listSync(recursive: true)
    .whereType<File>()
    .firstWhere((f) => f.uri.pathSegments.last == name, orElse: () => _fail('no $name under ${dir.path}'));

Map<String, String> _parse(List<String> args) {
  final options = <String, String>{};
  for (var i = 0; i < args.length; i += 2) {
    if (!args[i].startsWith('--') || i + 1 >= args.length) _fail('usage: --name my_app --org com.example, or --native <app>');
    options[args[i].substring(2)] = args[i + 1];
  }
  return options;
}

Future<void> _run(String executable, List<String> args, Directory dir) async {
  print('\$ $executable ${args.join(' ')}');
  final process = await Process.start(
    executable,
    args,
    workingDirectory: dir.path,
    mode: ProcessStartMode.inheritStdio,
    runInShell: true,
  );
  if (await process.exitCode != 0) _fail('$executable ${args.first} failed');
}

Never _fail(String message) {
  stderr.writeln('create_app: $message');
  exit(1);
}
