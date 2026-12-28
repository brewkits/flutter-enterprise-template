import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:core_network_api/i_rest_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/utils/download_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _RestClient extends Mock implements IRestClient {}

class _Adapter implements HttpClientAdapter {
  _Adapter({this.wait, this.answer});
  final Future<void>? wait;
  final ResponseBody Function(RequestOptions)? answer;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    await wait;
    if (answer case final answer?) return answer(o);
    return ResponseBody.fromBytes([1, 2, 3], 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('downloads');
    await di.reset();
  });
  tearDown(() async {
    await dir.delete(recursive: true);
    await di.reset();
  });

  void registerClient({Future<void>? wait, ResponseBody Function(RequestOptions)? answer}) {
    final client = _RestClient();
    // Like RestClient's download Dio: raw bytes.
    when(client.getDioForDownload).thenReturn(
      Dio(BaseOptions(responseType: ResponseType.bytes))..httpClientAdapter = _Adapter(wait: wait, answer: answer),
    );
    // As the app registers it: under the interface (@LazySingleton(as: IRestClient)).
    di.registerSingleton<IRestClient>(client);
  }

  test('can be created in the app, where RestClient is registered as IRestClient', () async {
    registerClient();
    final controller = DownloadController();
    addTearDown(controller.dispose);

    final result = await controller.downloadFile(
      url: 'https://cdn.example.com/a.pdf',
      filename: 'a.pdf',
      saveDirectory: dir.path,
    );

    expect(result.isSuccess, isTrue);
    expect(File(result.savedPath!).readAsBytesSync(), [1, 2, 3]);
  });

  test('a file name cannot place the file outside the save directory', () async {
    registerClient();
    final controller = DownloadController();
    addTearDown(controller.dispose);

    final result = await controller.downloadFile(
      url: 'https://cdn.example.com/x',
      filename: '../../evil.sh',
      saveDirectory: dir.path,
    );

    expect(result.isSuccess, isTrue);
    expect(File(result.savedPath!).parent.path, dir.path);
    expect(result.savedPath, endsWith('evil.sh'));
  });

  test('disposing while a download runs does not throw when it ends', () async {
    final release = Completer<void>();
    registerClient(wait: release.future);
    final controller = DownloadController();

    final download = controller.downloadFile(url: 'https://cdn.example.com/x', returnBytes: true);
    await Future<void>.delayed(Duration.zero);
    controller.dispose(); // the page closed
    release.complete();

    expect((await download).isSuccess, isTrue);
  });

  test('a second file of the same name gets a number', () async {
    registerClient();
    final controller = DownloadController();
    addTearDown(controller.dispose);
    final paths = [
      for (final name in ['a.pdf', 'a.pdf', 'a.pdf', 'README', 'README', '..'])
        (await controller.downloadFile(url: 'https://x', filename: name, saveDirectory: dir.path)).savedPath!,
    ];
    expect(paths.map((p) => p.split('/').last), [
      'a.pdf', 'a (1).pdf', 'a (2).pdf', 'README', 'README (1)', 'download',
    ]);
  });

  test('says why a download failed', () async {
    final controllers = <DownloadController>[];
    addTearDown(() {
      for (final c in controllers) {
        c.dispose();
      }
    });
    Future<DownloadResult> download(ResponseBody Function(RequestOptions) answer) async {
      await di.reset();
      registerClient(answer: answer);
      final controller = DownloadController();
      controllers.add(controller);
      final result = await controller.downloadFile(url: 'https://x', returnBytes: true);
      expect(controller.isDownloading, isFalse);
      return result;
    }

    ResponseBody Function(RequestOptions) status(int code) => (_) => ResponseBody.fromBytes([1], code);
    ResponseBody Function(RequestOptions) fails(DioExceptionType type) =>
        (o) => throw DioException(requestOptions: o, type: type);

    for (final (answer, error) in [
      (status(403), DownloadErrorType.expiredOrNotFound),
      (status(404), DownloadErrorType.expiredOrNotFound),
      (status(401), DownloadErrorType.invalidResponse),
      (status(418), DownloadErrorType.unknown),
      (status(503), DownloadErrorType.serverError),
      (fails(DioExceptionType.connectionTimeout), DownloadErrorType.connectionTimeout),
      (fails(DioExceptionType.receiveTimeout), DownloadErrorType.connectionTimeout),
      (fails(DioExceptionType.connectionError), DownloadErrorType.networkError),
      (fails(DioExceptionType.cancel), DownloadErrorType.unknown),
      ((RequestOptions _) => ResponseBody.fromBytes([], 200), DownloadErrorType.emptyFile),
    ]) {
      final result = await download(answer);
      expect(result.isSuccess, isFalse);
      expect(result.errorType, error);
    }
  });

  test('one download at a time; a folder that is not there is reported', () async {
    final release = Completer<void>();
    registerClient(wait: release.future);
    final controller = DownloadController();
    addTearDown(controller.dispose);
    var changes = 0;
    controller.addListener(() => changes++);
    final first = controller.downloadFile(url: 'https://x', filename: 'a', saveDirectory: '${dir.path}/missing');
    expect(controller.isDownloading, isTrue);
    expect((await controller.downloadFile(url: 'https://x', returnBytes: true)).isSuccess, isFalse);
    release.complete();
    expect((await first).errorType, DownloadErrorType.unknown);
    expect(changes, 2);
  });
}
