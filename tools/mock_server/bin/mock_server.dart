import 'dart:io';

import 'package:flutter_base_mock_server/mock_server.dart';

/// `dart run bin/mock_server.dart [--port 8787] [--retire-app-key]`
///
/// `--retire-app-key`: refuse the app-key (v1) signature, as a backend that
/// switched it off (pair with `AppExtensions(appKeySigning: false)`).
///
/// Environment: MOCK_API_KEY overrides the shared X-Api-Key.
Future<void> main(List<String> args) async {
  var port = 8787;
  final idx = args.indexOf('--port');
  if (idx >= 0 && idx + 1 < args.length) {
    port = int.parse(args[idx + 1]);
  }
  final key = Platform.environment['MOCK_API_KEY'];
  final retire = args.contains('--retire-app-key');
  final server = await MockServer.start(
    port: port,
    config: ServerConfig(apiKey: key ?? 'mock-api-key', appKeySignatureRetired: retire),
  );
  stdout.writeln('flutter_base mock server listening on ${server.baseUri}');
  stdout.writeln('control plane: POST /__chaos  GET /__state  GET /__stats  POST /__reset');

  ProcessSignal.sigint.watch().listen((_) async {
    await server.close();
    exit(0);
  });
}
