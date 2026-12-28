import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// [Connectivity] a test turns on and off with [setOnline]. Starts online.
class FakeConnectivity implements Connectivity {
  List<ConnectivityResult> _current = const [ConnectivityResult.wifi];
  final _changes = StreamController<List<ConnectivityResult>>.broadcast();

  void setOnline({required bool online}) {
    _current = online ? const [ConnectivityResult.wifi] : const [ConnectivityResult.none];
    _changes.add(_current);
  }

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => _current;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => _changes.stream;
}
