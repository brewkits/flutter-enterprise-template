import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_base_core/infrastructure/media/media_remote_data_source.dart';
import 'package:flutter_base_core/network/model/media_request.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer s3;
  late Directory dir;
  final received = <(String method, String? type, List<int> body)>[];
  var status = 200;

  setUp(() async {
    status = 200;
    received.clear();
    dir = await Directory.systemTemp.createTemp('s3');
    s3 = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    s3.listen((request) async {
      final body = await request.expand((b) => b).toList();
      received.add((request.method, request.headers.contentType?.mimeType, body));
      request.response.statusCode = status;
      await request.response.close();
    });
  });
  tearDown(() async {
    await s3.close(force: true);
    await dir.delete(recursive: true);
  });

  MediaRemoteDataSource source([Object? data]) => MediaRemoteDataSource(
    StubRestClient((r) => Response(requestOptions: r, statusCode: 200, data: {'data': data})),
  );

  test('a file goes to storage as it is, with its type', () async {
    final file = File('${dir.path}/a.png')..writeAsBytesSync([1, 2, 3]);
    final other = File('${dir.path}/a.unknownext')..writeAsBytesSync([4]);
    final url = 'http://127.0.0.1:${s3.port}/bucket/a?signature=x';
    await source().uploadToS3(file: file, presignedUrl: url);
    await source().uploadToS3(file: other, presignedUrl: url);
    expect(received.map((r) => (r.$1, r.$2)), [('PUT', 'image/png'), ('PUT', 'application/octet-stream')]);
    expect(received.first.$3, [1, 2, 3]);
  });

  test('a failed upload says what went wrong', () async {
    final file = File('${dir.path}/a.png')..writeAsBytesSync([1]);
    status = 403;
    final url = 'http://127.0.0.1:${s3.port}/a';
    Matcher says(String text) => throwsA(isA<Exception>().having((e) => '$e', 'text', contains(text)));
    await expectLater(source().uploadToS3(file: file, presignedUrl: url), says('status 403'));
    await s3.close(force: true);
    await expectLater(source().uploadToS3(file: file, presignedUrl: url), says('Network connection error'));
    await expectLater(source().uploadToS3(file: File('${dir.path}/none'), presignedUrl: url), says('Cannot read file'));
  });

  test('reads upload and download addresses', () async {
    final media = await source([
      {'id': 1, 'url': 'https://s3/u', 's3_path': 'a/b.png', 'purpose': 'avatar'},
    ]).getPresignedUrls(PresignedUrlRequest(items: []));
    expect(media.single.purpose, 'avatar');
    expect(await source({'url': 'https://s3/d'}).getDownloadUrl(DownloadUrlRequest(id: 1)), 'https://s3/d');
    expect(await source(<String, dynamic>{}).getDownloadUrl(DownloadUrlRequest(id: 1)), isNull);
  });
}
