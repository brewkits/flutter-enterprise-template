import 'package:injectable/injectable.dart';
import 'package:uuid/uuid.dart';

@injectable
class RandomUtil {
  String generate16CharKey() {
    final fullUuid = const Uuid().v4();
    final cleanUuid = fullUuid.replaceAll('-', '');
    return cleanUuid.substring(0, 16);
  }
}
