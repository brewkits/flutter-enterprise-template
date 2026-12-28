// Re-exports the single source of truth for rootNavigatorKey, language
// helpers, and global app state. All callers that previously imported this
// file continue to work — and now share the SAME GlobalKey instance that
// GoRouter assigns as its navigatorKey.
//
// Previously this file defined its own rootNavigatorKey, which was a DIFFERENT
// GlobalKey object from the one in core_context.dart. GoRouter used
// core_context.dart's key, so toast_util.dart and text_theme.dart (which
// imported this file) always received a null context — toasts would silently
// fail to display.
export 'package:flutter_base_core/app/core_context.dart'
    show language, languageOrNull, rootNavigatorKey;
export 'package:flutter_base_core/app/core_global.dart'
    show appSetting, environment;
