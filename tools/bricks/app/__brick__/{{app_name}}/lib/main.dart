import 'package:flutter_base_runtime/run_flutter_base.dart' show runFlutterBase;
import 'package:{{app_name}}/{{app_name}}_extensions.dart';

void main() => runFlutterBase(extensions: {{app_name.camelCase()}}Extensions);
