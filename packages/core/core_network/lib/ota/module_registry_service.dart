import 'dart:async';
import 'dart:convert';

import 'package:core_domain/config/core_global.dart';
import 'package:core_domain/config/environment.dart';
import 'package:core_domain/services/i_performance_service.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_utils/asymmetric_verifier.dart';
import 'package:core_utils/log_util.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

// ── Domain ──────────────────────────────────────────────────────────────────

/// Manifest entry returned by the Module Registry server.
class ModuleMetadata {
  const ModuleMetadata({
    required this.name,
    required this.version,
    required this.sduiUrl,
    required this.checksum,
    this.signature = '',
  });

  factory ModuleMetadata.fromJson(Map<String, dynamic> json) => ModuleMetadata(
    name: json['name'] as String,
    version: json['version'] as String,
    sduiUrl: json['sdui_url'] as String,
    checksum: json['checksum'] as String? ?? '',
    signature: json['signature'] as String? ?? '',
  );

  final String name;
  final String version;

  /// URL that returns a SDUI JSON payload for this module.
  final String sduiUrl;

  /// Hex SHA-256 of the SDUI JSON body as served (optionally `sha256:`
  /// prefixed). Required: content whose body does not match is not rendered.
  final String checksum;

  /// Base64 RSA-PSS SHA-256 signature of [signedPayload]
  /// (`tools/deploy_ota_cdn.dart` makes it). The checksum alone only shows
  /// that manifest and content agree; whoever can replace one on the CDN can
  /// replace both.
  final String signature;

  /// The exact string that is signed. The name and version are part of it, so
  /// one module's signed content cannot be served as another's.
  String get signedPayload => jsonEncode({'checksum': checksum, 'name': name, 'version': version});
}

/// Contract for the OTA Module Registry.
///
/// In Phase 4, this service queries a backend manifest, fetches the SDUI
/// JSON for a given module, and caches it locally so [OtaModuleWrapper] can
/// render it without a network round-trip on every build.
///
/// Because Dart AOT cannot load arbitrary compiled code at runtime, the
/// "module" payload is a **SDUI JSON tree** rendered by [SDUIComponentRegistry].
/// This gives true OTA capability for layout and content without breaking
/// iOS App Store policy (guideline 2.5.2).
abstract class IModuleRegistryService {
  /// Returns metadata for [moduleName] from the remote manifest, or `null`
  /// if the module is not in the registry.
  Future<ModuleMetadata?> getModuleInfo(String moduleName);

  /// Fetches the SDUI JSON from [metadata.sduiUrl] and returns the parsed map.
  /// Returns `null` on network error, or when the body does not match
  /// [ModuleMetadata.checksum] (an empty checksum never matches).
  Future<Map<String, dynamic>?> fetchModuleContent(ModuleMetadata metadata);

  /// Returns a locally-cached SDUI map for [moduleName], or `null` if not yet
  /// fetched. Avoids an async gap when rendering the first frame.
  Map<String, dynamic>? getCachedContent(String moduleName);
}

// ── Implementation ──────────────────────────────────────────────────────────

@LazySingleton(as: IModuleRegistryService)
class ModuleRegistryServiceImpl implements IModuleRegistryService {
  ModuleRegistryServiceImpl(
    this._restClient, {
    @ignoreParam bool? acceptDecodedBodies,
    @ignoreParam String manifestUrl = _defaultManifestUrl,
    @ignoreParam String publicKeyPem = _publicKey,
  }) : _acceptDecodedBodies = acceptDecodedBodies,
       _manifestUrl = manifestUrl,
       _publicKeyPem = publicKeyPem;

  /// Whether a body that arrives already decoded (a Map) is used. Its bytes
  /// are gone, so its checksum cannot be checked: only MockInterceptor (dev
  /// and demo flavors) produces one. Elsewhere it is refused — otherwise any
  /// interceptor or transformer that decoded the body would switch the
  /// integrity check off. Defaults to the flavor.
  final bool? _acceptDecodedBodies;

  bool get _decodedBodiesAccepted =>
      _acceptDecodedBodies ??
      (environment.flavor == Flavor.dev || environment.flavor == Flavor.demo);

  /// The public key module signatures are checked with: the base64 lines of
  /// the PEM file, without line breaks, as
  /// `--dart-define=OTA_MODULE_PUBLIC_KEY=...`.
  static const _publicKey = String.fromEnvironment('OTA_MODULE_PUBLIC_KEY');
  final String _publicKeyPem;

  /// Whether [metadata] may be used. With a key every module must be signed.
  /// Without one, production refuses all modules, and the other flavors take
  /// them unsigned, so the mock server needs no key.
  bool _isTrusted(ModuleMetadata metadata) {
    if (_publicKeyPem.isEmpty) {
      if (environment.flavor != Flavor.production) return true;
      Log.e('ModuleRegistry: OTA_MODULE_PUBLIC_KEY is not set — modules are refused in production');
      return false;
    }
    return AsymmetricSignatureVerifier(_publicKeyPem).verify(metadata.signedPayload, metadata.signature);
  }

  final IRestClient _restClient;

  /// In-memory cache: moduleName → SDUI JSON map.
  final _cache = <String, Map<String, dynamic>>{};

  /// In-memory manifest cache.
  List<ModuleMetadata>? _manifest;

  /// URL of the manifest JSON. Override via di for different environments.
  ///
  /// **If left unset (the default), the entire registry silently disables
  /// itself** — [getModuleInfo] always returns `null` after logging a debug
  /// line, with no error and no crash. This is intentional for flavors that
  /// don't serve OTA modules, but is easy to mistake for a broken feature.
  /// Set `OTA_MANIFEST_URL` via `--dart-define` (or the env file) for any
  /// flavor that should actually serve OTA modules.
  ///
  /// Manifest schema:
  /// ```json
  /// [
  ///   { "name": "promo_banner", "version": "1.2", "sdui_url": "https://...", "checksum": "abc123", "signature": "..." },
  ///   { "name": "flash_sale",   "version": "2.0", "sdui_url": "https://...", "checksum": "def456", "signature": "..." }
  /// ]
  /// ```
  static const _defaultManifestUrl = String.fromEnvironment('OTA_MANIFEST_URL');
  final String _manifestUrl;

  @override
  Future<ModuleMetadata?> getModuleInfo(String moduleName) async {
    if (_manifestUrl.isEmpty) {
      Log.d('ModuleRegistry: OTA_MANIFEST_URL not set — registry disabled');
      return null;
    }

    try {
      _manifest ??= await _fetchManifest();
      return _manifest?.where((m) => m.name == moduleName).firstOrNull;
    } on Object catch (e) {
      // Also a manifest of the wrong shape: the app shows no module.
      Log.e(
        'ModuleRegistry: failed to get module info for $moduleName',
        error: e,
      );
      return null;
    }
  }

  @override
  Future<Map<String, dynamic>?> fetchModuleContent(
    ModuleMetadata metadata,
  ) async {
    try {
      if (!_isTrusted(metadata)) {
        Log.w('ModuleRegistry: ${metadata.name} v${metadata.version} is not signed with our key — content rejected');
        return null;
      }
      final response = await _get(metadata.sduiUrl);
      final data = response.data;
      if (data == null) return null;

      final Map<String, dynamic> decoded;
      if (data is Map<String, dynamic>) {
        // Only MockInterceptor (dev/demo flavors) hands back a decoded map:
        // real responses are requested as plain text so they can be hashed.
        if (!_decodedBodiesAccepted) {
          Log.w(
            'ModuleRegistry: ${metadata.name} arrived decoded, so its checksum '
            'cannot be checked — content rejected',
          );
          return null;
        }
        decoded = data;
      } else if (data is String && data.isNotEmpty) {
        if (!checksumMatches(data, metadata.checksum)) {
          Log.w(
            'ModuleRegistry: checksum mismatch or missing for '
            '${metadata.name} v${metadata.version} — content rejected',
          );
          return null;
        }
        final parsed = jsonDecode(data);
        if (parsed is! Map<String, dynamic>) {
          Log.w('ModuleRegistry: unexpected SDUI schema for ${metadata.name}');
          return null;
        }
        decoded = parsed;
      } else {
        return null;
      }

      _cache[metadata.name] = decoded;
      Log.d(
        'ModuleRegistry: cached SDUI for ${metadata.name} v${metadata.version}',
      );
      return decoded;
    } on Exception catch (e) {
      Log.e(
        'ModuleRegistry: failed to fetch content for ${metadata.name}',
        error: e,
      );
      return null;
    }
  }

  /// Whether [body] hashes to [expected], a hex SHA-256 optionally prefixed
  /// with `sha256:`. An empty [expected] never matches: content without a
  /// checksum is not rendered.
  @visibleForTesting
  static bool checksumMatches(String body, String expected) {
    var want = expected.trim().toLowerCase();
    if (want.startsWith('sha256:')) want = want.substring(7);
    if (want.isEmpty) return false;
    return sha256.convert(utf8.encode(body)).toString() == want;
  }

  /// GETs an absolute URL through a Dio with no API credentials attached
  /// (the manifest and module files usually live on a CDN), as plain text so
  /// the body can be checked against its checksum.
  Future<Response<dynamic>> _get(String url) {
    final uri = Uri.parse(url);
    final dio = uri.hasScheme
        ? _restClient.getDio(customUrl: uri.origin)
        : _restClient.getDio();
    return dio.get<dynamic>(
      url,
      options: Options(responseType: ResponseType.plain),
    );
  }

  @override
  Map<String, dynamic>? getCachedContent(String moduleName) =>
      _cache[moduleName];

  Future<List<ModuleMetadata>> _fetchManifest() async {
    final response = await _get(_manifestUrl);
    final data = response.data;
    if (data == null) return [];

    // MockInterceptor returns an already-decoded List; real servers return a String.
    final List<dynamic> list;
    if (data is List) {
      list = data;
    } else if (data is String && data.isNotEmpty) {
      list = jsonDecode(data) as List<dynamic>;
    } else {
      return [];
    }

    final modules = <ModuleMetadata>[];
    for (final entry in list.whereType<Map<String, dynamic>>()) {
      try {
        modules.add(ModuleMetadata.fromJson(entry));
      } on Object catch (e) {
        // One bad entry does not take the other modules with it.
        Log.w('ModuleRegistry: skipped a manifest entry', error: e);
      }
    }
    return modules;
  }
}

// ── OtaModuleWrapper ─────────────────────────────────────────────────────────

/// A widget that renders an OTA module as a SDUI JSON tree.
///
/// On first build it checks [IModuleRegistryService] for a cached payload,
/// then kicks off a background fetch to refresh it. The next build after the
/// fetch shows the latest version without a loading spinner.
///
/// Falls back to [fallbackWidget] when the registry is disabled or the module
/// cannot be fetched.
class OtaModuleWrapper extends StatefulWidget {
  const OtaModuleWrapper({
    required this.moduleName,
    required this.registry,
    this.fallbackWidget,
    this.performance,
    super.key,
  });

  final String moduleName;
  final IModuleRegistryService registry;
  final Widget? fallbackWidget;

  /// Where fetch and render traces go. Defaults to the app's
  /// [IPerformanceService] when one is registered, and to none otherwise.
  /// Calling Firebase directly here threw in builds without Firebase, and
  /// the slot then showed a spinner for ever.
  final IPerformanceService? performance;

  @override
  State<OtaModuleWrapper> createState() => _OtaModuleWrapperState();
}

class _OtaModuleWrapperState extends State<OtaModuleWrapper> {
  Map<String, dynamic>? _sduiContent;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _sduiContent = widget.registry.getCachedContent(widget.moduleName);
    if (_sduiContent != null) {
      _loading = false;
      _trackRenderPerformance('cache');
    } else {
      _fetch();
    }
  }

  IPerformanceService? get _perf =>
      widget.performance ??
      (GetIt.instance.isRegistered<IPerformanceService>()
          ? GetIt.instance.get<IPerformanceService>()
          : null);

  Future<void> _fetch() async {
    final trace = _perf?.startTrace('ota_module_fetch_${widget.moduleName}');
    Map<String, dynamic>? content;
    try {
      final meta = await widget.registry.getModuleInfo(widget.moduleName);
      if (meta != null && mounted) {
        content = await widget.registry.fetchModuleContent(meta);
      }
    } on Object catch (e) {
      // A slot that cannot load shows its fallback; it never spins for ever.
      Log.w('OtaModuleWrapper: ${widget.moduleName} failed to load: $e');
    } finally {
      unawaited(trace?.stop());
    }
    if (!mounted) return;

    setState(() {
      _sduiContent = content;
      _loading = false;
    });
    if (content != null) _trackRenderPerformance('network');
  }

  void _trackRenderPerformance(String source) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Log.d('OtaModuleWrapper: rendered ${widget.moduleName} from $source');
      final trace = _perf?.startTrace('ota_module_render_${widget.moduleName}');
      if (trace == null) return;
      trace.putAttribute('source', source);
      unawaited(trace.stop());
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final content = _sduiContent;
    if (content == null) {
      return widget.fallbackWidget ?? const SizedBox.shrink();
    }

    // Wrap in RepaintBoundary so OTA content updates don't trigger full-page
    // repaints on the surrounding scaffold.
    return RepaintBoundary(child: _SduiRenderer(node: content));
  }
}

/// Lightweight renderer that delegates to the registry built into flutter_base_ui.
/// Imported lazily to avoid a hard dep from flutter_base_core → flutter_base_ui.
class _SduiRenderer extends StatelessWidget {
  const _SduiRenderer({required this.node});
  final Map<String, dynamic> node;

  @override
  Widget build(BuildContext context) {
    // Uses SduiWidgetFactory from flutter_base_core (already a dep of this package).
    // For the full SDUIComponentRegistry (flutter_base_ui), register a custom
    // builder via IModuleRegistryService or use SduiBuilder directly at the
    // feature layer where flutter_base_ui is available.
    final type = node['type'] as String?;
    if (type == null) return const SizedBox.shrink();
    return SduiWidgetFactoryDelegate.build(node, context);
  }
}

/// Thin delegate so flutter_base_core doesn't need to import flutter_base_ui.
/// The app layer registers a concrete implementation at startup via [register].
abstract class SduiWidgetFactoryDelegate {
  static Widget Function(Map<String, dynamic> node, BuildContext ctx) _builder =
      (node, ctx) => const SizedBox.shrink();

  static void register(
    Widget Function(Map<String, dynamic> node, BuildContext ctx) builder,
  ) => _builder = builder;

  static Widget build(Map<String, dynamic> node, BuildContext ctx) =>
      _builder(node, ctx);
}
