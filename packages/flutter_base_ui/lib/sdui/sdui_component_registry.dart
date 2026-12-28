import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/components/button/app_buttons.dart';
import 'package:flutter_base_ui/components/input_text_field.dart';
import 'package:flutter_base_ui/sdui/sdui_action_handler.dart';

typedef SDUIComponentBuilder =
    Widget Function(
      Map<String, dynamic> props,
      BuildContext context,
    );

/// Registry that maps JSON type strings to Flutter widget builders.
///
/// Register custom components at app startup via [SDUIComponentRegistry.register].
/// Built-in components cover the most common layout and content primitives.
class SDUIComponentRegistry {
  SDUIComponentRegistry._();

  static final Map<String, SDUIComponentBuilder> _builders = {
    // ── Layout ──────────────────────────────────────────────────────────────
    'column': (props, ctx) => Column(
      mainAxisAlignment: _parseMainAxisAlignment(
        props['mainAxisAlignment'] as String?,
      ),
      crossAxisAlignment: _parseCrossAxisAlignment(
        props['crossAxisAlignment'] as String?,
      ),
      mainAxisSize: _parseMainAxisSize(props['mainAxisSize'] as String?),
      children: _parseChildren(props['children'], ctx),
    ),
    'row': (props, ctx) => Row(
      mainAxisAlignment: _parseMainAxisAlignment(
        props['mainAxisAlignment'] as String?,
      ),
      crossAxisAlignment: _parseCrossAxisAlignment(
        props['crossAxisAlignment'] as String?,
      ),
      mainAxisSize: _parseMainAxisSize(props['mainAxisSize'] as String?),
      children: _parseChildren(props['children'], ctx),
    ),
    'stack': (props, ctx) => Stack(
      alignment: _parseAlignment(props['alignment'] as String?),
      children: _parseChildren(props['children'], ctx),
    ),
    'padding': (props, ctx) => Padding(
      padding: _parseEdgeInsets(props['padding']),
      child: _parseChild(props['child'], ctx),
    ),
    'center': (props, ctx) => Center(child: _parseChild(props['child'], ctx)),
    'spacer': (_, __) => const Spacer(),
    'flexible': (props, ctx) => Flexible(
      flex: (props['flex'] as num?)?.toInt() ?? 1,
      child: _parseChild(props['child'], ctx) ?? const SizedBox.shrink(),
    ),
    'sized_box': (props, ctx) => SizedBox(
      width: (props['width'] as num?)?.toDouble(),
      height: (props['height'] as num?)?.toDouble(),
      child: _parseChild(props['child'], ctx),
    ),
    'container': (props, ctx) => Container(
      width: (props['width'] as num?)?.toDouble(),
      height: (props['height'] as num?)?.toDouble(),
      padding: _parseEdgeInsetsNullable(props['padding']),
      margin: _parseEdgeInsetsNullable(props['margin']),
      decoration: _parseBoxDecoration(props),
      child: _parseChild(props['child'], ctx),
    ),
    'scroll': (props, ctx) {
      final axis = props['axis'] == 'horizontal'
          ? Axis.horizontal
          : Axis.vertical;
      final child = props['child'] != null
          ? _parseChild(props['child'], ctx)
          : (axis == Axis.horizontal
              ? Row(children: _parseChildren(props['children'], ctx))
              : Column(children: _parseChildren(props['children'], ctx)));
      return SingleChildScrollView(scrollDirection: axis, child: child);
    },

    // ── Content ─────────────────────────────────────────────────────────────
    'text': (props, ctx) {
      var style = _parseTextStyle(props['style'], ctx);
      // Allow a top-level "color" prop to override the theme style's color.
      final colorOverride = _parseColor(props['color'] as String?);
      if (colorOverride != null) {
        style = (style ?? const TextStyle()).copyWith(color: colorOverride);
      }
      return Text(
        props['text'] as String? ?? '',
        style: style,
        textAlign: _parseTextAlign(props['textAlign'] as String?),
        maxLines: (props['maxLines'] as num?)?.toInt(),
        overflow: _parseTextOverflow(props['overflow'] as String?),
      );
    },
    // RepaintBoundary isolates image decode / fade-in repaints from the
    // surrounding layout — critical on SDUI screens with many network images.
    'image': (props, _) {
      final radius = (props['borderRadius'] as num?)?.toDouble();
      final image = CachedNetworkImage(
        imageUrl: props['url'] as String? ?? '',
        width: (props['width'] as num?)?.toDouble(),
        height: (props['height'] as num?)?.toDouble(),
        fit: _parseBoxFit(props['fit'] as String?),
        placeholder: (_, __) =>
            const Center(child: CircularProgressIndicator()),
        errorWidget: (_, __, ___) => const Icon(Icons.broken_image),
      );
      return RepaintBoundary(
        child: radius != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: image,
              )
            : image,
      );
    },
    'icon': (props, _) => Icon(
      _parseIconData(props['icon'] as String?),
      size: (props['size'] as num?)?.toDouble(),
      color: _parseColor(props['color'] as String?),
    ),
    'divider': (props, _) => Divider(
      thickness: (props['thickness'] as num?)?.toDouble() ?? 1,
      color: _parseColor(props['color'] as String?),
      indent: (props['indent'] as num?)?.toDouble(),
      endIndent: (props['endIndent'] as num?)?.toDouble(),
    ),

    // ── Interactive ──────────────────────────────────────────────────────────
    'primary_button': (props, ctx) => PrimaryButton(
      text: props['text'] as String? ?? '',
      onPressed: () =>
          SDUIActionHandler.handle(props['action'] ?? props['onPressed'], ctx),
      isDisabled: props['isDisabled'] as bool? ?? false,
      isLoading: props['isLoading'] as bool? ?? false,
    ),
    'text_field': (props, _) => _SduiTextField(
      hintText: props['hint'] as String?,
      title: props['label'] as String?,
    ),
    'card': (props, ctx) {
      var child = _parseChild(props['child'], ctx);
      final padding = _parseEdgeInsetsNullable(props['padding']);
      if (padding != null && child != null) {
        child = Padding(padding: padding, child: child);
      }
      return Card(
        elevation: (props['elevation'] as num?)?.toDouble() ?? 1,
        color: _parseColor(props['color'] as String?),
        shape: props['borderRadius'] != null
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  (props['borderRadius'] as num).toDouble(),
                ),
              )
            : null,
        child: child,
      );
    },
    'link': (props, ctx) => InkWell(
      onTap: () => SDUIActionHandler.handle(props['onTap'], ctx),
      child:
          _parseChild(props['child'], ctx) ??
          Text(
            props['text'] as String? ?? '',
            style: TextStyle(
              color: Theme.of(ctx).colorScheme.primary,
              decoration: TextDecoration.underline,
            ),
          ),
    ),
    // A one-line announcement strip, e.g. "Combo: 59.000đ" over a menu.
    // { "type": "banner", "props": { "text": "...", "color": "#RRGGBB",
    //   "onTap": { ...action } } }
    'banner': (props, ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      final background =
          _parseColor(props['color'] as String?) ?? scheme.primaryContainer;
      final foreground = AppThemeData.readableOn(
        background,
        preferred: scheme.onPrimaryContainer,
      );
      final onTap = props['onTap'];
      return Material(
        color: background,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap == null
              ? null
              : () => SDUIActionHandler.handle(onTap, ctx),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Row(
              children: [
                Icon(Icons.campaign_outlined, size: 20, color: foreground),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    props['text'] as String? ?? '',
                    style: TextStyle(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
    'carousel': (props, ctx) {
      final children = _parseChildren(props['children'], ctx);
      final height = (props['height'] as num?)?.toDouble() ?? 200;
      final viewportFraction = (props['viewportFraction'] as num?)?.toDouble() ?? 0.9;
      return _SduiCarousel(
        height: height,
        viewportFraction: viewportFraction,
        children: children,
      );
    },
    'shimmer': (props, _) {
      final width = (props['width'] as num?)?.toDouble();
      final height = (props['height'] as num?)?.toDouble() ?? 20;
      final radius = (props['borderRadius'] as num?)?.toDouble() ?? 4.0;
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.grey.withAlpha(50),
          borderRadius: BorderRadius.circular(radius),
        ),
      );
    },
    'accordion': (props, ctx) {
      final title = props['title'] as String? ?? '';
      final content = _parseChild(props['content'], ctx) ?? const SizedBox.shrink();
      return ExpansionTile(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: content,
          ),
        ],
      );
    },
  };

  /// Builds a widget from a JSON component descriptor.
  static Widget build(
    String type,
    Map<String, dynamic> props,
    BuildContext context,
  ) {
    final builder = _builders[type];
    if (builder != null) return builder(props, context);

    // Debug: show a visible error so developers notice missing types immediately.
    if (kDebugMode) {
      return Container(
        padding: const EdgeInsets.all(8),
        color: Colors.red.withAlpha(40),
        child: Text(
          'SDUI: unknown type "$type"',
          style: const TextStyle(color: Colors.red, fontSize: 12),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  /// Adds or overrides a component type at runtime.
  static void register(String type, SDUIComponentBuilder builder) {
    _builders[type] = builder;
  }

  // ── Parsers ────────────────────────────────────────────────────────────────

  static List<Widget> _parseChildren(dynamic children, BuildContext ctx) {
    if (children is! List) return [];
    return children
        .whereType<Map<String, dynamic>>()
        .map(
          (c) => build(
            c['type'] as String? ?? '',
            c['props'] as Map<String, dynamic>? ?? {},
            ctx,
          ),
        )
        .toList();
  }

  static Widget? _parseChild(dynamic child, BuildContext ctx) {
    if (child is! Map<String, dynamic>) return null;
    return build(
      child['type'] as String? ?? '',
      child['props'] as Map<String, dynamic>? ?? {},
      ctx,
    );
  }

  static TextStyle? _parseTextStyle(dynamic value, BuildContext ctx) {
    if (value is String) {
      final tt = Theme.of(ctx).textTheme;
      return switch (value) {
        'displayLarge' => tt.displayLarge,
        'displayMedium' => tt.displayMedium,
        'displaySmall' => tt.displaySmall,
        'headlineLarge' => tt.headlineLarge,
        'headlineMedium' => tt.headlineMedium,
        'headlineSmall' => tt.headlineSmall,
        'titleLarge' => tt.titleLarge,
        'titleMedium' => tt.titleMedium,
        'titleSmall' => tt.titleSmall,
        'bodyLarge' => tt.bodyLarge,
        'bodyMedium' => tt.bodyMedium,
        'bodySmall' => tt.bodySmall,
        'labelLarge' => tt.labelLarge,
        'labelMedium' => tt.labelMedium,
        'labelSmall' => tt.labelSmall,
        _ => null,
      };
    }
    if (value is Map<String, dynamic>) {
      return TextStyle(
        fontSize: (value['fontSize'] as num?)?.toDouble(),
        fontWeight: _parseFontWeight(value['fontWeight'] as String?),
        color: _parseColor(value['color'] as String?),
        letterSpacing: (value['letterSpacing'] as num?)?.toDouble(),
        height: (value['lineHeight'] as num?)?.toDouble(),
        decoration: value['underline'] == true
            ? TextDecoration.underline
            : null,
      );
    }
    return null;
  }

  static FontWeight? _parseFontWeight(String? value) => switch (value) {
    'w100' || 'thin' => FontWeight.w100,
    'w200' || 'extraLight' => FontWeight.w200,
    'w300' || 'light' => FontWeight.w300,
    'w400' || 'normal' => FontWeight.w400,
    'w500' || 'medium' => FontWeight.w500,
    'w600' || 'semiBold' => FontWeight.w600,
    'w700' || 'bold' => FontWeight.w700,
    'w800' || 'extraBold' => FontWeight.w800,
    'w900' || 'black' => FontWeight.w900,
    _ => null,
  };

  static Color? _parseColor(String? value) {
    if (value == null) return null;
    final hex = value.replaceFirst('#', '');
    try {
      if (hex.length == 6) return Color(int.parse('FF$hex', radix: 16));
      if (hex.length == 8) return Color(int.parse(hex, radix: 16));
    } on FormatException catch (_) {}
    return null;
  }

  static BoxDecoration? _parseBoxDecoration(Map<String, dynamic> props) {
    final color = _parseColor(props['color'] as String?);
    final radius = (props['borderRadius'] as num?)?.toDouble();
    final borderColor = _parseColor(props['borderColor'] as String?);
    final borderWidth = (props['borderWidth'] as num?)?.toDouble();

    if (color == null && radius == null && borderColor == null) return null;
    return BoxDecoration(
      color: color,
      borderRadius: radius != null ? BorderRadius.circular(radius) : null,
      border: borderColor != null
          ? Border.all(color: borderColor, width: borderWidth ?? 1)
          : null,
    );
  }

  static IconData _parseIconData(String? value) => switch (value) {
    'home' => Icons.home,
    'search' => Icons.search,
    'person' => Icons.person,
    'settings' => Icons.settings,
    'favorite' => Icons.favorite,
    'star' => Icons.star,
    'close' => Icons.close,
    'check' => Icons.check,
    'arrow_back' => Icons.arrow_back,
    'arrow_forward' => Icons.arrow_forward,
    'add' => Icons.add,
    'remove' => Icons.remove,
    'edit' => Icons.edit,
    'delete' => Icons.delete,
    'share' => Icons.share,
    'info' => Icons.info,
    'warning' => Icons.warning,
    'error' => Icons.error,
    'notification' => Icons.notifications,
    'camera' => Icons.camera_alt,
    _ => Icons.widgets,
  };

  static MainAxisAlignment _parseMainAxisAlignment(String? value) =>
      MainAxisAlignment.values.firstWhere(
        (e) => e.name == value,
        orElse: () => MainAxisAlignment.start,
      );

  static CrossAxisAlignment _parseCrossAxisAlignment(String? value) =>
      CrossAxisAlignment.values.firstWhere(
        (e) => e.name == value,
        orElse: () => CrossAxisAlignment.center,
      );

  static MainAxisSize _parseMainAxisSize(String? value) =>
      value == 'min' ? MainAxisSize.min : MainAxisSize.max;

  static Alignment _parseAlignment(String? value) => switch (value) {
    'topLeft' => Alignment.topLeft,
    'topCenter' => Alignment.topCenter,
    'topRight' => Alignment.topRight,
    'centerLeft' => Alignment.centerLeft,
    'center' => Alignment.center,
    'centerRight' => Alignment.centerRight,
    'bottomLeft' => Alignment.bottomLeft,
    'bottomCenter' => Alignment.bottomCenter,
    'bottomRight' => Alignment.bottomRight,
    _ => Alignment.center,
  };

  static EdgeInsetsGeometry _parseEdgeInsets(dynamic value) {
    if (value is num) return EdgeInsets.all(value.toDouble());
    if (value is Map<String, dynamic>) {
      return EdgeInsetsDirectional.only(
        start: ((value['start'] ?? value['left'] ?? 0) as num).toDouble(),
        end: ((value['end'] ?? value['right'] ?? 0) as num).toDouble(),
        top: ((value['top'] ?? 0) as num).toDouble(),
        bottom: ((value['bottom'] ?? 0) as num).toDouble(),
      );
    }
    return EdgeInsets.zero;
  }

  static EdgeInsetsGeometry? _parseEdgeInsetsNullable(dynamic value) {
    if (value == null) return null;
    return _parseEdgeInsets(value);
  }

  static TextAlign _parseTextAlign(String? value) =>
      TextAlign.values.firstWhere(
        (e) => e.name == value,
        orElse: () => TextAlign.start,
      );

  static TextOverflow _parseTextOverflow(String? value) => switch (value) {
    'ellipsis' => TextOverflow.ellipsis,
    'clip' => TextOverflow.clip,
    'fade' => TextOverflow.fade,
    _ => TextOverflow.clip,
  };

  static BoxFit _parseBoxFit(String? value) => BoxFit.values.firstWhere(
    (e) => e.name == value,
    orElse: () => BoxFit.cover,
  );
}

class _SduiTextField extends StatefulWidget {
  const _SduiTextField({
    this.hintText,
    this.title,
  });

  final String? hintText;
  final String? title;

  @override
  State<_SduiTextField> createState() => _SduiTextFieldState();
}

class _SduiTextFieldState extends State<_SduiTextField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InputTextField(
      controller: _controller,
      hintText: widget.hintText,
      title: widget.title,
    );
  }
}

class _SduiCarousel extends StatefulWidget {
  const _SduiCarousel({
    required this.children,
    required this.height,
    required this.viewportFraction,
  });

  final List<Widget> children;
  final double height;
  final double viewportFraction;

  @override
  State<_SduiCarousel> createState() => _SduiCarouselState();
}

class _SduiCarouselState extends State<_SduiCarousel> {
  late final PageController _controller;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: widget.viewportFraction);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: PageView(
        controller: _controller,
        children: widget.children
            .map((child) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: child,
                ))
            .toList(),
      ),
    );
  }
}
