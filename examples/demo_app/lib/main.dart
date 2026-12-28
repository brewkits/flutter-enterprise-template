import 'package:flutter_base_runtime/run_flutter_base.dart' show runFlutterBase;
import 'package:flutter_base_demo_app/demo_extensions.dart';

/// The base app with the example features added through [demoExtensions].
void main() => runFlutterBase(extensions: demoExtensions);
