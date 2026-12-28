import 'package:flutter/widgets.dart';

/// An extra entry on the home page that opens another route.
///
/// The base app registers none. An app built on the base (or the demo app in
/// `examples/demo_app`) registers a [HomeShortcuts] in GetIt to list its own
/// pages on the home screen without changing this package.
class HomeShortcut {
  const HomeShortcut({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
    this.color,
  });

  /// Localized title, resolved when the home page is built.
  final String Function(BuildContext context) title;

  /// Localized subtitle, resolved when the home page is built.
  final String Function(BuildContext context) subtitle;

  final IconData icon;

  /// Accent for the card's icon; the home page picks one when null.
  final Color? color;

  /// GoRouter location to open.
  final String route;
}

/// The shortcuts shown on the home page, in order. Register one instance in
/// GetIt; when none is registered, the home page shows only its own entries.
class HomeShortcuts {
  const HomeShortcuts(this.items);

  final List<HomeShortcut> items;
}
