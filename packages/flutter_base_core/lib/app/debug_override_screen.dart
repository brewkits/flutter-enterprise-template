import 'dart:async';

import 'package:core_domain/domain/feature_flag.dart';
import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/services/feature_toggle_service.dart';
import 'package:flutter_base_core/storage/local_storage/local_storage.dart';
import 'package:flutter_phoenix/flutter_phoenix.dart';

/// Debug-only screen for QA/developers. Provides three control sections:
///
/// - **App Info** — current flavor and active API URL (read-only).
/// - **API URL Override** — runtime base-URL switch; takes effect on restart.
/// - **Feature Flags** — per-flag local overrides that win over Remote Config.
///
/// Access via [DebugTapDetector] (5-tap gesture on any screen). This screen is
/// a no-op in production: the route is never registered and [DebugTapDetector]
/// renders its child directly.
class DebugOverrideScreen extends StatefulWidget {
  const DebugOverrideScreen({super.key});

  static const routeName = '/debug-override';

  @override
  State<DebugOverrideScreen> createState() => _DebugOverrideScreenState();
}

class _DebugOverrideScreenState extends State<DebugOverrideScreen> {
  late final TextEditingController _urlController;
  late final LocalStorage _storage;
  late final IFeatureToggleService _toggleService;
  late final FeatureFlagOverrides? _overrides;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _storage = di.get<LocalStorage>();
    _toggleService = di.get<IFeatureToggleService>();
    final toggles = _toggleService;
    _overrides = toggles is FeatureFlagOverrides ? toggles as FeatureFlagOverrides : null;
    _urlController = TextEditingController(text: environment.apiUrl);
    _loadSavedUrl();
  }

  Future<void> _loadSavedUrl() async {
    final saved = await _storage.read<String>(StorageKey.debugApiUrlOverride);
    if (mounted && saved != null && saved.isNotEmpty) {
      _urlController.text = saved;
    }
  }

  Future<void> _saveUrl() async {
    setState(() => _saving = true);
    final url = _urlController.text.trim();
    await _storage.write(
      StorageKey.debugApiUrlOverride,
      url.isEmpty ? null : url,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          url.isEmpty
              ? 'Override cleared. Tap ↻ to rebirth and restore compile-time URL.'
              : 'Saved. Tap ↻ (top-right) to rebirth and apply: $url',
        ),
      ),
    );
  }

  Future<void> _clearUrl() async {
    _urlController.clear();
    await _saveUrl();
  }

  Future<void> _setFlagOverride(FeatureFlag flag, {required bool value}) async {
    await _overrides?.setLocalOverride(flag, value: value);
    if (mounted) setState(() {});
  }

  Future<void> _clearFlagOverride(FeatureFlag flag) async {
    await _overrides?.clearLocalOverride(flag);
    if (mounted) setState(() {});
  }

  Future<void> _clearAllFlagOverrides() async {
    await _overrides?.clearAllLocalOverrides();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Debug Menu'),
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.restart_alt),
            tooltip: 'Rebirth App — re-runs DI and applies all saved overrides',
            onPressed: () => Phoenix.rebirth(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          // ── A: App Info ──────────────────────────────────────────────────
          const _SectionHeader(title: 'App Info'),
          ListTile(
            dense: true,
            title: const Text('Flavor'),
            trailing: Text(
              environment.flavor.name,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
          ListTile(
            dense: true,
            title: const Text('Active API URL'),
            subtitle: SelectableText(
              environment.apiUrl,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
          const Divider(),

          // ── B: API URL Override ──────────────────────────────────────────
          const _SectionHeader(title: 'API URL Override'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Leave blank to use the compile-time URL. '
                  'Change takes effect on the next app restart.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'https://api.example.com',
                    labelText: 'API Base URL',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _saving ? null : _saveUrl,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepOrange,
                          foregroundColor: Colors.white,
                        ),
                        child: _saving
                            ? const SizedBox(
                                height: 16,
                                width: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Save'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton(
                      onPressed: _saving ? null : _clearUrl,
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(),

          // ── C: Feature Flags ─────────────────────────────────────────────
          _SectionHeader(
            title: 'Feature Flags',
            action: TextButton(
              onPressed: _clearAllFlagOverrides,
              child: const Text(
                'Clear All',
                style: TextStyle(color: Colors.deepOrange),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(
              'Local overrides win over Remote Config values.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          for (final flag in FeatureFlag.values) _buildFlagTile(flag),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildFlagTile(FeatureFlag flag) {
    final localOverride = _overrides?.getLocalOverride(flag);
    final effectiveValue = _toggleService.isEnabled(flag);
    final hasOverride = localOverride != null;

    return SwitchListTile(
      title: Text(flag.remoteKey),
      subtitle: Text(
        hasOverride ? 'Local override: $localOverride' : 'Remote / default',
        style: TextStyle(
          fontSize: 11,
          color: hasOverride ? Colors.deepOrange : Colors.grey,
        ),
      ),
      secondary: hasOverride
          ? IconButton(
              icon: const Icon(Icons.close, size: 18),
              tooltip: 'Clear override',
              onPressed: () => unawaited(_clearFlagOverride(flag)),
            )
          : null,
      value: effectiveValue,
      onChanged: (val) => unawaited(_setFlagOverride(flag, value: val)),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Colors.deepOrange,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Wraps [child] with a hidden gesture that triggers [onTriggered] after
/// [_requiredTaps] rapid taps. The tap counter resets after [_resetDelay] of
/// inactivity, so accidental single taps never accumulate across time.
///
/// In production this is a transparent no-op — [child] is rendered directly
/// with zero overhead (no [GestureDetector], no [Timer]).
class DebugTapDetector extends StatefulWidget {
  const DebugTapDetector({
    required this.child,
    this.onTriggered,
    super.key,
  });

  final Widget child;

  /// Called when the required tap count is reached. If null, taps are still
  /// counted but nothing happens when the threshold is hit.
  final VoidCallback? onTriggered;

  @override
  State<DebugTapDetector> createState() => _DebugTapDetectorState();
}

class _DebugTapDetectorState extends State<DebugTapDetector> {
  int _tapCount = 0;
  Timer? _resetTimer;

  static const int _requiredTaps = 5;
  static const Duration _resetDelay = Duration(seconds: 2);

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  void _onTap() {
    _tapCount++;
    _resetTimer?.cancel();
    if (_tapCount >= _requiredTaps) {
      _tapCount = 0;
      widget.onTriggered?.call();
    } else {
      _resetTimer = Timer(_resetDelay, () => _tapCount = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (environment.flavor == Flavor.production) return widget.child;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _onTap,
      child: widget.child,
    );
  }
}
