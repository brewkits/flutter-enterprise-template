import 'package:core_domain/privacy/telemetry_consent.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/l10n/localizations.dart' as core_l10n;

/// Asks the user whether the app may send each of [purposes].
///
/// "Don't allow" and "Allow all" are the same size and weight, so refusing
/// takes no more effort than agreeing; "Choose for each" shows one switch per
/// purpose, all off. [onSubmit] gets one answer per purpose.
class ConsentSheet extends StatefulWidget {
  const ConsentSheet({required this.purposes, required this.onSubmit, super.key});

  final Set<ConsentPurpose> purposes;
  final ValueChanged<Map<ConsentPurpose, bool>> onSubmit;

  @override
  State<ConsentSheet> createState() => _ConsentSheetState();
}

class _ConsentSheetState extends State<ConsentSheet> {
  bool _choosing = false;
  late final Map<ConsentPurpose, bool> _choices = {for (final p in _ordered) p: false};

  List<ConsentPurpose> get _ordered =>
      ConsentPurpose.values.where(widget.purposes.contains).toList();

  void _submitAll({required bool granted}) =>
      widget.onSubmit({for (final p in _ordered) p: granted});

  @override
  Widget build(BuildContext context) {
    final l10n = core_l10n.AppLocalizations.of(context)!;
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.consentTitle, style: textTheme.titleLarge),
          const SizedBox(height: 12),
          Text(l10n.consentBody, style: textTheme.bodyMedium),
          const SizedBox(height: 8),
          for (final purpose in _ordered)
            if (_choosing)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(consentPurposeTitle(l10n, purpose)),
                subtitle: Text(consentPurposeDetail(l10n, purpose)),
                value: _choices[purpose]!,
                onChanged: (value) => setState(() => _choices[purpose] = value),
              )
            else
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(consentPurposeTitle(l10n, purpose)),
                subtitle: Text(consentPurposeDetail(l10n, purpose)),
              ),
          const SizedBox(height: 16),
          if (_choosing)
            FilledButton(
              onPressed: () => widget.onSubmit(Map.of(_choices)),
              child: Text(l10n.consentSave),
            )
          else ...[
            // Equal weight on purpose: refusing must be as easy as agreeing.
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: () => _submitAll(granted: false),
                    child: Text(l10n.consentDecline, textAlign: TextAlign.center),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: () => _submitAll(granted: true),
                    child: Text(l10n.consentAllowAll, textAlign: TextAlign.center),
                  ),
                ),
              ],
            ),
            TextButton(
              onPressed: () => setState(() => _choosing = true),
              child: Text(l10n.consentChooseEach),
            ),
          ],
        ],
      ),
    );
  }
}

/// The short name of [purpose], as shown on the sheet and in Settings.
String consentPurposeTitle(core_l10n.AppLocalizations l10n, ConsentPurpose purpose) =>
    switch (purpose) {
      ConsentPurpose.analytics => l10n.consentAnalytics,
      ConsentPurpose.crashReports => l10n.consentCrashReports,
    };

/// One line on what [purpose] sends and why.
String consentPurposeDetail(core_l10n.AppLocalizations l10n, ConsentPurpose purpose) =>
    switch (purpose) {
      ConsentPurpose.analytics => l10n.consentAnalyticsDetail,
      ConsentPurpose.crashReports => l10n.consentCrashReportsDetail,
    };
