import 'dart:io';
import 'dart:typed_data';

import 'package:core_error/ssl_pinning_exception.dart';
import 'package:core_network/certificate_pin.dart';
import 'package:core_network/pinned_http_client_adapter.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// A local HTTPS server with a throwaway certificate for `localhost`,
/// counting the requests that actually reach it.
class _TlsServer {
  late HttpServer server;
  late String certPath;
  late String certificatePin;
  late String keyPin;
  late String opensslKeyPin;
  int requestsReceived = 0;

  Future<void> start(Directory dir) async {
    final key = '${dir.path}/key.pem';
    certPath = '${dir.path}/cert.pem';
    final r = await Process.run('openssl', [
      'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1',
      '-subj', '/CN=localhost', '-addext', 'subjectAltName=DNS:localhost',
      // Apple platforms (macOS 10.15+, iOS 13+) refuse a TLS server
      // certificate without this usage ("application verification failure"),
      // so without it these tests failed on macOS and passed only on Linux.
      // Every CA-issued server certificate carries it.
      '-addext', 'extendedKeyUsage=serverAuth',
      '-keyout', key, '-out', certPath,
    ]);
    if (r.exitCode != 0) throw StateError('openssl failed: ${r.stderr}');
    final der = Uint8List.fromList(
      (await Process.run('openssl', ['x509', '-in', certPath, '-outform', 'DER'], stdoutEncoding: null))
          .stdout as List<int>,
    );
    certificatePin = CertificatePin.certificatePinOf(der);
    keyPin = CertificatePin.publicKeyPinOf(der);
    final spki = await Process.run('sh', [
      '-c',
      'openssl x509 -in $certPath -pubkey -noout | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64',
    ]);
    opensslKeyPin = 'sha256/${(spki.stdout as String).trim()}';
    final ctx = SecurityContext()
      ..useCertificateChain(certPath)
      ..usePrivateKey(key);
    server = await HttpServer.bindSecure(InternetAddress.loopbackIPv4, 0, ctx);
    server.listen((req) async {
      requestsReceived++;
      req.response
        ..statusCode = 200
        ..write('{"ok":true}');
      await req.response.close();
    });
  }

  String url({String host = 'localhost'}) => 'https://$host:${server.port}';

  /// A context that trusts this server's certificate, standing in for the
  /// platform's CA store.
  SecurityContext trusting() => SecurityContext()..setTrustedCertificates(certPath);
}

void main() {
  final hasOpenssl = Process.runSync('which', ['openssl']).exitCode == 0;
  late Directory dir;
  late _TlsServer tls;

  setUpAll(() async {
    HttpOverrides.global = null; // flutter_test stubs HttpClient otherwise
    if (!hasOpenssl) return;
    dir = await Directory.systemTemp.createTemp('pin_test');
    tls = _TlsServer();
    await tls.start(dir);
  });

  tearDownAll(() async {
    if (!hasOpenssl) return;
    await tls.server.close(force: true);
    await dir.delete(recursive: true);
  });

  Dio client(List<String> pins, {SecurityContext Function()? context, String host = 'localhost'}) =>
      Dio(BaseOptions(baseUrl: tls.url(host: host)))
        ..httpClientAdapter = PinnedHttpClientAdapter(
          fingerprints: () => pins,
          trustedContext: context ?? tls.trusting,
        );

  Future<Object?> errorOf(Future<Object?> request) async {
    try {
      await request;
    } on DioException catch (e) {
      return e;
    }
    return null;
  }

  test('the public-key pin matches what openssl computes', () {
    expect(tls.keyPin, tls.opensslKeyPin);
    expect(CertificatePin.isValid(tls.keyPin), isTrue);
    expect(CertificatePin.isValid(tls.certificatePin), isTrue);
    expect(CertificatePin.isValid('sha256/not-base64'), isFalse);
  }, skip: !hasOpenssl);

  test('a matching public-key pin connects', () async {
    final res = await client([tls.keyPin]).get<dynamic>('/ok');
    expect(res.statusCode, 200);
  }, skip: !hasOpenssl);

  test('a certificate pin shipped earlier still connects', () async {
    final res = await client([tls.certificatePin.toLowerCase()]).get<dynamic>('/ok');
    expect(res.statusCode, 200);
  }, skip: !hasOpenssl);

  test(
      'a wrong pin is refused before anything is sent: the server never '
      'receives the request, its token or its body', () async {
    final before = tls.requestsReceived;
    final error = await errorOf(client(['sha256/${'A' * 43}=']).post<dynamic>(
      '/transfers',
      data: {'amount': 1000},
      options: Options(headers: {'Authorization': 'Bearer secret'}),
    ));
    expect(error, isA<DioException>());
    final dioError = error! as DioException;
    expect(dioError.type, DioExceptionType.badCertificate);
    expect(dioError.error, isA<SslPinningException>());
    expect((dioError.error! as SslPinningException).fingerprint, tls.keyPin);
    expect(tls.requestsReceived, before);
  }, skip: !hasOpenssl);

  test('the normal certificate checks still run: an untrusted certificate is '
      'refused even when its pin matches', () async {
    final before = tls.requestsReceived;
    final error = await errorOf(
      client([tls.keyPin], context: SecurityContext.new).get<dynamic>('/ok'),
    );
    expect(error, isA<DioException>());
    expect((error! as DioException).error, isNot(isA<SslPinningException>()));
    expect(tls.requestsReceived, before);
  }, skip: !hasOpenssl);

  test('a certificate for another host name is refused even when its pin matches', () async {
    final before = tls.requestsReceived;
    final error = await errorOf(client([tls.keyPin], host: '127.0.0.1').get<dynamic>('/ok'));
    expect(error, isA<DioException>());
    expect(tls.requestsReceived, before);
  }, skip: !hasOpenssl);

  test('pins are read on every handshake (OTA updates apply)', () async {
    final pins = <String>['00' * 32];
    final dio = client(pins);
    await expectLater(dio.get<dynamic>('/a'), throwsA(isA<DioException>()));
    pins.add(tls.keyPin);
    final res = await dio.get<dynamic>('/b');
    expect(res.statusCode, 200);
  }, skip: !hasOpenssl);

  test('rejects data that is not a certificate', () {
    expect(() => CertificatePin.subjectPublicKeyInfoOf(Uint8List.fromList([0x30, 0x03, 1, 2, 3])),
        throwsFormatException);
    expect(CertificatePin.matches(Uint8List(0), const ['not a pin']), isFalse);
  });
}
