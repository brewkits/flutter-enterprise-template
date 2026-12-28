import 'dart:io';

import 'package:flutter_base_core/infrastructure/media/media.dart';
import 'package:flutter_base_core/infrastructure/media/media_remote_data_source.dart';
import 'package:flutter_base_core/infrastructure/media/media_repository.dart';
import 'package:flutter_base_core/network/model/media_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Remote extends Mock implements MediaRemoteDataSource {}

void main() {
  late Directory dir;
  late _Remote remote;
  late MediaRepository repository;

  setUpAll(() {
    registerFallbackValue(PresignedUrlRequest(items: const []));
    registerFallbackValue(File('x'));
  });

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('media');
    remote = _Remote();
    repository = MediaRepositoryImpl(remote);
    when(() => remote.uploadToS3(file: any(named: 'file'), presignedUrl: any(named: 'presignedUrl')))
        .thenAnswer((_) async {});
  });
  tearDown(() => dir.delete(recursive: true));

  File fileOf(String name, int bytes) =>
      File('${dir.path}/$name')..writeAsBytesSync(List.filled(bytes, 0));

  void serverGives(List<Media> media) =>
      when(() => remote.getPresignedUrls(any())).thenAnswer((_) async => media);

  Media presigned(String key) => Media(url: 'https://s3.example.com/$key?sig', s3Path: key);

  test('the 10 MB limit applies by default, one file or several', () async {
    final big = fileOf('big.bin', 10 * 1024 * 1024 + 1);
    serverGives([presigned('a'), presigned('b')]);

    await expectLater(repository.uploadFile(big, purpose: 'avatar'), throwsException);
    await expectLater(
      repository.uploadFiles([fileOf('small.bin', 10), big], purpose: 'avatar'),
      throwsException,
    );
    verifyNever(() => remote.uploadToS3(file: any(named: 'file'), presignedUrl: any(named: 'presignedUrl')));
  });

  test('the upload says what the file is for', () async {
    serverGives([presigned('a')]);

    await repository.uploadFile(fileOf('a.png', 10), purpose: 'avatar');

    final request = verify(() => remote.getPresignedUrls(captureAny())).captured.single as PresignedUrlRequest;
    expect(request.items.single.purpose, 'avatar');
  });

  test('too few or empty upload URLs from the server fail clearly, nothing is sent', () async {
    serverGives([presigned('a')]); // two files, one URL
    await expectLater(
      repository.uploadFiles([fileOf('a', 1), fileOf('b', 1)], purpose: 'avatar'),
      throwsA(isA<Exception>().having((e) => '$e', 'message', contains('upload URL'))),
    );

    serverGives([Media(url: '', s3Path: 'a')]);
    await expectLater(
      repository.uploadFile(fileOf('c', 1), purpose: 'avatar'),
      throwsA(isA<Exception>().having((e) => '$e', 'message', contains('upload URL'))),
    );
    verifyNever(() => remote.uploadToS3(file: any(named: 'file'), presignedUrl: any(named: 'presignedUrl')));
  });
}
