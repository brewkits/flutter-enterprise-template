import 'dart:async';

import 'package:core_domain/logging/core_log.dart';
import 'package:core_domain/constants/enum/toast_type.dart';
import 'package:core_error/error_message.dart';
import 'package:flutter/foundation.dart';

/// [EffectRelay] is a mixin for Cubits to dispatch one-time UI events (Effects).
/// Unlike State, Effects are consumed once and never re-fired on rebuild.
///
/// Uses a buffered event queue to ensure events dispatched before the UI starts
/// listening (e.g. during rapid initialization) are not lost.
mixin EffectRelay {
  static const int _kMaxBufferSize = 50;

  final StreamController<BaseEffect> _effectController =
      StreamController<BaseEffect>.broadcast();
  final List<BaseEffect> _bufferedEffects = [];

  Stream<BaseEffect> get effectStream => _effectController.stream;

  /// True once [closeRelay] ran: listening then gets nothing.
  bool get isRelayClosed => _effectController.isClosed;

  /// Delivers [effect] to the page now, or buffers it until a page listens.
  ///
  /// Buffers whenever nobody is listening at this moment, not only before the
  /// first listener: a cubit that outlives its page (a singleton, or one kept
  /// while the page is rebuilt) would otherwise lose effects sent between the
  /// old page unsubscribing and the new one subscribing.
  ///
  /// Does nothing once the relay is closed. A request that finishes after its
  /// page was closed (for example, the user left the login page while a check
  /// was running) used to throw "Cannot add new events after calling close".
  void dispatchEffect(BaseEffect effect) {
    if (_effectController.isClosed) {
      CoreLog.log(
        'EffectRelay: ${effect.runtimeType} dropped, relay already closed.',
      );
      return;
    }
    if (!_effectController.hasListener) {
      if (_bufferedEffects.length >= _kMaxBufferSize) {
        CoreLog.log(
          'EffectRelay: buffer overflow limit ($_kMaxBufferSize) reached. Dropping oldest effect.',
          level: 900,
        );
        _bufferedEffects.removeAt(0);
      }
      _bufferedEffects.add(effect);
    } else {
      _effectController.add(effect);
    }
  }

  /// Synchronously drains any buffered effects through [handler].
  ///
  /// Called by BasePageState immediately after `effectStream.listen()` so that
  /// effects dispatched before the UI subscribed are not lost.
  void drainBufferedEffects(void Function(BaseEffect) handler) {
    if (_bufferedEffects.isEmpty) return;
    final toProcess = List<BaseEffect>.of(_bufferedEffects);
    _bufferedEffects.clear();
    for (final effect in toProcess) {
      handler(effect);
    }
  }

  void closeRelay() {
    _effectController.close();
    _bufferedEffects.clear();
  }
}

// ── Effect definitions ────────────────────────────────────────────────────────

@immutable
abstract class BaseEffect {
  const BaseEffect();
}

class NavigationEffect extends BaseEffect {
  const NavigationEffect({
    required this.route,
    this.arguments,
    this.replacement = false,
  });
  final String route;
  final dynamic arguments;
  final bool replacement;
}

class PopEffect extends BaseEffect {
  const PopEffect({this.result});
  final dynamic result;
}

class ShowToastEffect extends BaseEffect {
  const ShowToastEffect({
    required this.message,
    this.type = ToastType.info,
    this.duration,
    this.errorData,
  });
  final String message;
  final ToastType type;
  final Duration? duration;

  /// When non-null the UI layer resolves the display string from [errorData]
  /// via apiCode → localized text rather than using [message].
  final ErrorMessage? errorData;
}

class ShowDialogEffect extends BaseEffect {
  const ShowDialogEffect({required this.message, this.title = '', this.type});
  final String message;
  final String title;
  final ErrorUiType? type;
}

class SessionExpiredEffect extends BaseEffect {
  const SessionExpiredEffect();
}
