import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:core_error/ssl_pinning_exception.dart';
import 'package:core_network/certificate_pin.dart';
import 'package:core_utils/log_util.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';

/// Dio adapter that checks the server's certificate pin before anything is
/// sent, on top of the platform's normal certificate checks.
///
/// Each HTTPS connection is opened by the adapter itself
/// (`HttpClient.connectionFactory`) with the platform's trusted roots, so the
/// TLS handshake first does everything an unpinned app does: the chain to a
/// trusted CA, the validity dates and the host name. Only once that passes,
/// and before the HTTP client writes the request line, headers or body, the
/// server certificate is compared with the pins; a connection that fails is
/// closed with nothing sent. `IOHttpClientAdapter.validateCertificate`, by
/// contrast, runs only after the request has gone out.
///
/// Pins are public-key pins (`sha256/<base64>`) or, for pins shipped
/// earlier, whole-certificate fingerprints: see [CertificatePin]. They are
/// read on every handshake, so OTA updates (`PinningStore`) apply to new
/// connections at once.
///
/// A pin mismatch surfaces as a `DioException.badCertificate` whose `error`
/// is an [SslPinningException], which the global error handler maps to the
/// "update required" screen. A certificate the platform rejects fails as a
/// normal TLS error (`HandshakeException`), as it would without pinning.
///
/// Proxies are not used: a pinned connection always goes straight to the
/// host.
class PinnedHttpClientAdapter implements HttpClientAdapter {
  PinnedHttpClientAdapter({
    required List<String> Function() fingerprints,
    SecurityContext Function()? trustedContext,
  }) : _pins = fingerprints,
       _trustedContext = trustedContext ?? (() => SecurityContext.defaultContext);

  final List<String> Function() _pins;
  final SecurityContext Function() _trustedContext;

  /// host → public-key pin of the certificate most recently refused for it.
  final Map<String, String> _refused = <String, String>{};

  late final IOHttpClientAdapter _inner = IOHttpClientAdapter(
    createHttpClient: _createHttpClient,
  );

  HttpClient _createHttpClient() => HttpClient(context: _trustedContext())
    ..findProxy = ((_) => 'DIRECT')
    ..connectionFactory = _connect;

  Future<ConnectionTask<Socket>> _connect(Uri uri, String? proxyHost, int? proxyPort) async {
    if (uri.scheme != 'https') return Socket.startConnect(uri.host, uri.port);
    final task = await SecureSocket.startConnect(uri.host, uri.port, context: _trustedContext());
    return ConnectionTask.fromSocket(task.socket.then((socket) => _checkPin(uri.host, socket)), task.cancel);
  }

  /// Runs after the platform accepted the certificate, before any byte of
  /// the request is written.
  Socket _checkPin(String host, SecureSocket socket) {
    final certificate = socket.peerCertificate;
    if (certificate != null && CertificatePin.matches(certificate.der, _pins())) {
      _refused.remove(host);
      return socket;
    }
    final pin = certificate == null ? 'none' : _describe(certificate.der);
    _refused[host] = pin;
    socket.destroy();
    Log.e('❌ SSL PINNING FAILURE — host: $host | public key: $pin');
    throw SslPinningException(host: host, fingerprint: pin);
  }

  static String _describe(Uint8List der) {
    try {
      return CertificatePin.publicKeyPinOf(der);
    } on FormatException {
      return CertificatePin.certificatePinOf(der);
    }
  }

  /// Uppercase hex SHA-256 of a DER-encoded certificate: the older
  /// certificate-pin format. Prefer [CertificatePin.publicKeyPinOf].
  static String fingerprintOf(Uint8List der) => CertificatePin.certificatePinOf(der);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    try {
      return await _inner.fetch(options, requestStream, cancelFuture);
    } on Object {
      final refused = _refused.remove(options.uri.host);
      if (refused != null) {
        throw DioException.badCertificate(
          requestOptions: options,
          error: SslPinningException(host: options.uri.host, fingerprint: refused),
        );
      }
      rethrow;
    }
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);
}
