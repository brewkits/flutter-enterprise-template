import 'package:core_network_api/model/media_request.dart';
import 'package:core_network_api/src/utils/safe_json_converters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('numbers, texts and flags are read from whatever the server sends', () {
    const asInt = SafeIntConverter();
    for (final (json, value) in [(3, 3), (3.9, 3), ('3', 3), ('3.0', 3), ('x', 0), (null, 0), (true, 0), ('NaN', 0)]) {
      expect(asInt.fromJson(json), value, reason: '$json');
    }
    const asDouble = SafeDoubleConverter();
    for (final (json, value) in [(3, 3.0), (3.5, 3.5), ('3.5', 3.5), ('x', 0.0), (null, 0.0), (true, 0.0)]) {
      expect(asDouble.fromJson(json), value, reason: '$json');
    }
    const asBool = SafeBoolConverter();
    for (final (json, value) in [
      (true, true), (1, true), ('TRUE', true), ('1', true), (0, false), ('no', false), (null, false), (1.5, false),
    ]) {
      expect(asBool.fromJson(json), value, reason: '$json');
    }
    const asString = SafeStringConverter();
    for (final (json, value) in [('a', 'a'), (1, '1'), (null, '')]) {
      expect(asString.fromJson(json), value);
    }
    expect([asInt.toJson(1), asDouble.toJson(1.5), asBool.toJson(true), asString.toJson('a')], [1, 1.5, true, 'a']);
  });

  test('files of the same name get names of their own; the rest stays', () {
    PresignedUrlItem item(String name) => PresignedUrlItem(filename: name, purpose: 'avatar');
    final request = PresignedUrlRequest(
      items: [for (final n in ['a.png', 'a.png', 'README', 'README', 'a_1.png', 'a.png', '.env', '.env']) item(n)],
    )..resolveDuplicateFilenames();
    final names = request.items.map((i) => i.filename).toList();
    expect(names.toSet(), hasLength(names.length));
    expect(names.take(4), ['a.png', 'a_1.png', 'README', 'README_3']);
    expect(request.items.every((i) => i.purpose == 'avatar'), isTrue);

    final again = PresignedUrlRequest.fromJson(
      {'items': [for (final i in request.items) i.toJson()]},
    );
    expect(again.items.map((i) => i.filename), names);
    expect(DownloadUrlRequest.fromJson(DownloadUrlRequest(id: 3).toJson()).id, 3);
    expect(request.toJson().keys, ['items']);
  });
}
