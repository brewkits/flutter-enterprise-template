import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/presentation/sdui/sdui_widget_type.dart';
import 'package:flutter_base_core/router/i_navigation_service.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_core/presentation/sdui/sdui_link_policy.dart';
import 'package:url_launcher/url_launcher.dart';

/// Minimal SDUI renderer used by [SduiBuilder] to render feature-flag-driven
/// layouts fetched from [IFeatureToggleService.getJsonConfig].
///
/// Supports a focused set of layout primitives: text, banner, button, column,
/// row, scroll, padding, container, sized_box, divider.
///
/// For full-page backend-driven UI with richer components, use the
/// [SDUIRenderer] + [SDUIComponentRegistry] system in flutter_base_ui instead.
///
/// Schema per type:
/// - `text`      : `{ "type": "text", "content": "...", "style": { "bold": true, "size": 14 } }`
/// - `banner`    : `{ "type": "banner", "image_url": "...", "action": { "type": "navigate", "props": { "path": "/..." } } }`
/// - `button`    : `{ "type": "button", "label": "...", "action": { "type": "toast", "props": { "message": "..." } } }`
/// - `column`    : `{ "type": "column", "children": [ ...nodes ] }`
/// - `row`       : `{ "type": "row", "children": [ ...nodes ] }`
/// - `scroll`    : `{ "type": "scroll", "children": [ ...nodes ] }`
/// - `padding`   : `{ "type": "padding", "padding": 16, "child": { ...node } }`
/// - `container` : `{ "type": "container", "color": "#RRGGBB", "child": { ...node } }`
/// - `sized_box` : `{ "type": "sized_box", "width": 100, "height": 50 }`
/// - `divider`   : `{ "type": "divider", "thickness": 1, "color": "#EEEEEE" }`
class SduiWidgetFactory {
  const SduiWidgetFactory._();

  static Widget build(Map<String, dynamic> node) {
    // A malformed node (wrong value type for a field, unexpected shape) must
    // not crash the whole page — isolate the failure to just this subtree
    // and render nothing in its place, since this comes from a remote,
    // OTA-updatable JSON payload the client doesn't control.
    try {
      final type = SduiWidgetType.fromString(node['type'] as String?);
      return switch (type) {
        SduiWidgetType.text => _buildText(node),
        SduiWidgetType.banner => _buildBanner(node),
        SduiWidgetType.button => _buildButton(node),
        SduiWidgetType.column => _buildColumn(node),
        SduiWidgetType.row => _buildRow(node),
        SduiWidgetType.scroll => _buildScroll(node),
        SduiWidgetType.padding => _buildPadding(node),
        SduiWidgetType.container => _buildContainer(node),
        SduiWidgetType.sizedBox => _buildSizedBox(node),
        SduiWidgetType.divider => _buildDivider(node),
        SduiWidgetType.unknown => const SizedBox.shrink(),
      };
    } on Object catch (e, s) {
      Log.e('SduiWidgetFactory: Failed to build node $node', error: e, stackTrace: s);
      return const SizedBox.shrink();
    }
  }

  // ── Builders ───────────────────────────────────────────────────────────────

  static Widget _buildText(Map<String, dynamic> node) {
    final content = node['content'] as String? ?? '';
    final style = node['style'] as Map<String, dynamic>?;
    return Text(
      content,
      style: TextStyle(
        fontWeight: (style?['bold'] as bool? ?? false) ? FontWeight.bold : null,
        fontSize: (style?['size'] as num?)?.toDouble(),
        color: _parseColor(style?['color']),
      ),
      textAlign: _parseTextAlign(node['textAlign'] as String?),
    );
  }

  static Widget _buildBanner(Map<String, dynamic> node) {
    final imageUrl = node['image_url'] as String? ?? '';
    final action = node['action'];
    // RepaintBoundary isolates banner animation / load repaints from the page.
    final image = RepaintBoundary(
      child: Image.network(
        imageUrl,
        fit: BoxFit.cover,
        // A broken link is the sender's mistake, not a crash to report.
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    );
    if (action == null) return image;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => _handleAction(action),
        child: image,
      ),
    );
  }

  static Widget _buildButton(Map<String, dynamic> node) {
    final label = node['label'] as String? ?? '';
    final action = node['action'];
    return ElevatedButton(
      onPressed: () => _handleAction(action),
      child: Text(label),
    );
  }

  static Widget _buildColumn(Map<String, dynamic> node) =>
      Column(children: _parseChildren(node));

  static Widget _buildRow(Map<String, dynamic> node) =>
      Row(children: _parseChildren(node));

  static Widget _buildScroll(Map<String, dynamic> node) {
    final axis = node['axis'] == 'horizontal' ? Axis.horizontal : Axis.vertical;
    final children = _parseChildren(node);
    return SingleChildScrollView(
      scrollDirection: axis,
      child: axis == Axis.horizontal
          ? Row(children: children)
          : Column(children: children),
    );
  }

  static Widget _buildPadding(Map<String, dynamic> node) {
    final p = node['padding'];
    return Padding(
      padding: p is num ? EdgeInsets.all(p.toDouble()) : EdgeInsets.zero,
      child: node['child'] is Map<String, dynamic>
          ? build(node['child'] as Map<String, dynamic>)
          : null,
    );
  }

  static Widget _buildContainer(Map<String, dynamic> node) {
    final radius = (node['borderRadius'] as num?)?.toDouble();
    return Container(
      width: (node['width'] as num?)?.toDouble(),
      height: (node['height'] as num?)?.toDouble(),
      decoration: BoxDecoration(
        color: _parseColor(node['color']),
        borderRadius: radius != null ? BorderRadius.circular(radius) : null,
      ),
      child: node['child'] is Map<String, dynamic>
          ? build(node['child'] as Map<String, dynamic>)
          : null,
    );
  }

  static Widget _buildSizedBox(Map<String, dynamic> node) => SizedBox(
    width: (node['width'] as num?)?.toDouble(),
    height: (node['height'] as num?)?.toDouble(),
  );

  static Widget _buildDivider(Map<String, dynamic> node) => Divider(
    thickness: (node['thickness'] as num?)?.toDouble() ?? 1,
    color: _parseColor(node['color']),
  );

  // ── Action handler ─────────────────────────────────────────────────────────

  static void _handleAction(dynamic action) {
    if (action is String) {
      _launchUrl(action);
      return;
    }
    if (action is! Map<String, dynamic>) return;

    final type = action['type'] as String?;
    final props = action['props'] as Map<String, dynamic>? ?? {};

    switch (type) {
      case 'navigate':
        final path = props['path'] as String?;
        if (path == null) return;
        if (!SduiLinkPolicy.allowsRoute(path)) {
          Log.w('SduiWidgetFactory: blocked route from SDUI: $path');
          return;
        }
        di.get<INavigationService>().goTo(path);
      case 'toast':
        Log.d('SDUI toast: ${props['message']}');
      case 'url':
        final url = props['url'] as String?;
        if (url != null) _launchUrl(url);
    }
  }

  static Future<void> _launchUrl(String url) async {
    if (!SduiLinkPolicy.allowsUrl(url)) {
      Log.w('SduiWidgetFactory: blocked link from SDUI: $url');
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception catch (e) {
      Log.e('SduiWidgetFactory: Failed to launch URL $url', error: e);
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static List<Widget> _parseChildren(Map<String, dynamic> node) {
    final raw = node['children'];
    if (raw is! List) return [];
    return raw.whereType<Map<String, dynamic>>().map(build).toList();
  }

  static Color? _parseColor(dynamic value) {
    if (value is! String) return null;
    final hex = value.replaceFirst('#', '');
    try {
      if (hex.length == 6) return Color(int.parse('FF$hex', radix: 16));
      if (hex.length == 8) return Color(int.parse(hex, radix: 16));
    } on FormatException catch (_) {}
    return null;
  }

  static TextAlign _parseTextAlign(String? value) => switch (value) {
    'center' => TextAlign.center,
    'end' => TextAlign.end,
    'right' => TextAlign.right,
    _ => TextAlign.start,
  };
}
