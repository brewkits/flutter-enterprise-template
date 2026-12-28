import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/constants/enum/api_code.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_base_core/error/error_text.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_base_ui/components/primary_button.dart';

/// Gates [child] behind a biometric prompt before revealing it.
///
/// Use this to wrap a sensitive widget (an account balance, a stored card
/// number, a "transfer" button) so the user must re-authenticate before it
/// is shown or becomes interactive — the prompt is not fired automatically
/// on build; the user takes an explicit action to unlock.
///
/// If the device has no biometrics available/enrolled, [child] is revealed
/// directly by default rather than permanently locking content behind an
/// auth method the user can never satisfy. For content that must never show
/// without a check, set [openWhenUnavailable] to false (and offer the user
/// another way in, such as signing in again with the password).
///
/// Every text on it follows the app's language; an error is shown from its
/// code, never as the exception's own (English, technical) text.
class BiometricGate extends StatefulWidget {
  const BiometricGate({
    required this.child,
    required this.reason,
    super.key,
    this.biometricService,
    this.lockedMessage,
    this.unlockLabel,
    this.openWhenUnavailable = true,
  });

  /// The content revealed once the user successfully authenticates.
  final Widget child;

  /// Shown to the user by the system biometric prompt, explaining why
  /// authentication is required.
  final String reason;

  /// Overridable for testing; defaults to the DI-registered instance.
  final IBiometricService? biometricService;

  /// Defaults to the app's translation of "Authenticate to view this content".
  final String? lockedMessage;

  /// Defaults to the app's translation of "Unlock".
  final String? unlockLabel;

  /// Whether [child] shows when the device has no usable biometrics.
  final bool openWhenUnavailable;

  @override
  State<BiometricGate> createState() => _BiometricGateState();
}

class _BiometricGateState extends State<BiometricGate> {
  late final IBiometricService _service =
      widget.biometricService ?? di.get<IBiometricService>();

  bool _unlocked = false;
  bool _checking = false;
  ApiCode? _error;

  Future<void> _unlock() async {
    setState(() {
      _checking = true;
      _error = null;
    });

    try {
      final available = await _service.isAvailable();
      if (!available) {
        if (!mounted) return;
        setState(() {
          _unlocked = widget.openWhenUnavailable;
          _checking = false;
          _error = widget.openWhenUnavailable ? null : ApiCode.biometricUnavailable;
        });
        return;
      }

      final success = await _service.authenticate(
        localizedReason: widget.reason,
      );
      if (!mounted) return;
      setState(() {
        _unlocked = success;
        _checking = false;
        _error = success ? null : ApiCode.biometricFailed;
      });
    } on BiometricException catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = e.code;
      });
    } on Exception catch (e) {
      // IBiometricService's contract doesn't restrict isAvailable()/
      // authenticate() to only ever throw BiometricException — a narrower
      // catch here would leave _checking stuck true (unlock button
      // permanently disabled) for any implementation that throws a plain
      // Exception. The current BiometricServiceImpl never does this
      // (verified: both methods internally catch on Exception and return
      // false rather than rethrow), but this widget shouldn't rely on that
      // staying true for every possible implementation.
      if (!mounted) return;
      Log.w('BiometricGate: $e');
      setState(() {
        _checking = false;
        _error = ApiCode.biometricFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) return widget.child;
    final l = AppLocalizations.of(context);
    final lockedMessage = widget.lockedMessage ?? l?.biometricGateLocked ?? 'Authenticate to view this content';
    final unlockLabel = widget.unlockLabel ?? l?.biometricGateUnlock ?? 'Unlock';
    final error = _error;
    final errorText = error == null ? null : (l == null ? error.code : textForCode(error, l));

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 40),
            const SizedBox(height: 12),
            Semantics(
              label: lockedMessage,
              child: Text(lockedMessage, textAlign: TextAlign.center),
            ),
            if (errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                errorText,
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              title: unlockLabel,
              enabled: !_checking,
              onPressed: _unlock,
            ),
          ],
        ),
      ),
    );
  }
}
