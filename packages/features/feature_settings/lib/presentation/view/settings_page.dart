import 'dart:math' as math;

import 'dart:async';

import 'package:feature_settings/presentation/cubit/settings_cubit.dart';
import 'package:feature_settings/presentation/cubit/settings_state.dart';
import 'package:flutter/material.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_domain/constants/enum/language.dart';
import 'package:core_domain/constants/enum/toast_type.dart';
import 'package:core_global_states/consent_cubit.dart';
import 'package:core_global_states/language_cubit.dart';
import 'package:core_global_states/theme_cubit.dart';
import 'package:flutter_base_core/l10n/localizations.dart' as core_l10n;
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({required this.cubit, super.key});
  final SettingsCubit cubit;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState
    extends BasePageState<SettingsPage, SettingsData, SettingsCubit> {
  @override
  void initState() {
    super.initState();
    unawaited(cubit.loadBiometricLogin());
  }

  @override
  Widget buildContentState(
    BuildContext context,
    DataState<SettingsData> state,
  ) {
    // [REACTIVE I18N]: Use AppLocalizations.of(context) directly to ensure
    // the widget rebuilds when the locale changes.
    final language = core_l10n.AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          language.settings,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: state.maybeWhen(
        success: (data) => ListView(
          // On a tablet the rows keep a width that can be read across.
          padding: EdgeInsets.symmetric(
            horizontal: math.max(0, (MediaQuery.sizeOf(context).width - 720) / 2),
          ),
          children: [
            _buildLanguageTile(context, language),
            _buildThemeTile(context, language),
            if (cubit.consent.userCanChoose) ...[
              const Divider(),
              _buildPrivacySection(language),
            ],
            if (cubit.isSignedIn) ...[
              const Divider(),
              _buildAccountSection(context, data, language),
            ],
          ],
        ),
        orElse: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Widget _buildLanguageTile(
    BuildContext context,
    core_l10n.AppLocalizations language,
  ) {
    return BlocBuilder<LanguageCubit, Language>(
      builder: (context, currentLanguage) {
        final languageCubit = context.read<LanguageCubit>();
        return ListTile(
          leading: const Icon(Icons.language),
          title: Text(language.language),
          trailing: DropdownButton<Language>(
            value: currentLanguage,
            underline: const SizedBox(),
            onChanged: (newValue) {
              if (newValue != null) {
                languageCubit.setLanguage(newValue);
              }
            },
            items: [
              for (final lang in Language.supported)
                DropdownMenuItem(value: lang, child: Text(lang.name)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildThemeTile(
    BuildContext context,
    core_l10n.AppLocalizations language,
  ) {
    return BlocBuilder<ThemeCubit, AppTheme>(
      builder: (context, theme) {
        final themeCubit = context.read<ThemeCubit>();
        return SwitchListTile(
          secondary: const Icon(Icons.palette),
          title: Text(language.darkMode),
          value: theme == AppTheme.dark,
          onChanged: (value) => themeCubit.setTheme(
            value ? AppTheme.dark : AppTheme.light,
          ),
        );
      },
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold)),
  );

  /// One switch per purpose the app uses; the user's change applies at
  /// once to every integration.
  Widget _buildPrivacySection(core_l10n.AppLocalizations language) {
    return BlocBuilder<ConsentCubit, TelemetryConsent>(
      bloc: cubit.consent,
      builder: (context, consent) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(language.privacySection),
          for (final purpose in ConsentPurpose.values)
            if (cubit.consent.purposes.contains(purpose))
              SwitchListTile(
                title: Text(switch (purpose) {
                  ConsentPurpose.analytics => language.consentAnalytics,
                  ConsentPurpose.crashReports => language.consentCrashReports,
                }),
                subtitle: Text(switch (purpose) {
                  ConsentPurpose.analytics => language.consentAnalyticsDetail,
                  ConsentPurpose.crashReports => language.consentCrashReportsDetail,
                }),
                value: consent.allows(purpose),
                onChanged: (value) => cubit.setConsent(purpose, granted: value),
              ),
        ],
      ),
    );
  }

  Widget _buildAccountSection(
    BuildContext context,
    SettingsData data,
    core_l10n.AppLocalizations language,
  ) {
    final error = Theme.of(context).colorScheme.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(language.accountSection),
        if (data.showBiometricLogin)
          SwitchListTile(
            key: const Key('settings.biometricLogin'),
            secondary: const Icon(Icons.fingerprint),
            title: Text(language.biometricSetting),
            subtitle: Text(language.biometricSettingSubtitle),
            value: data.isBiometricLoginOn,
            onChanged: data.isChangingBiometricLogin
                ? null
                : (on) => cubit.setBiometricLogin(on: on, localizedReason: language.biometricEnableReason),
          ),
        ListTile(
          leading: data.isLoggingOut
              ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.logout),
          title: Text(language.logout),
          subtitle: Text(language.logoutSubtitle),
          enabled: !data.isLoggingOut && !data.isDeletingAccount,
          onTap: cubit.logout,
        ),
        ListTile(
          leading: data.isDeletingAccount
              ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(Icons.delete_forever_outlined, color: error),
          title: Text(language.deleteAccount, style: TextStyle(color: error)),
          subtitle: Text(language.deleteAccountSubtitle),
          enabled: !data.isDeletingAccount,
          onTap: () => _confirmDeleteAccount(context, language),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    core_l10n.AppLocalizations language,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final error = Theme.of(dialogContext).colorScheme.error;
        return AlertDialog(
          title: Text(language.deleteAccountConfirmTitle),
          content: SingleChildScrollView(
            child: Text(
              [
                language.deleteAccountConfirmBody,
                if (cubit.keepsPayingAfterDeletion) language.deleteAccountKeepsSubscription,
              ].join('\n\n'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(language.cancel),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: error),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(language.deleteAccount),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    final deleted = await cubit.deleteAccount();
    cubit.showToast(
      message: deleted ? language.accountDeleted : language.deleteAccountFailed,
      type: deleted ? ToastType.success : ToastType.error,
    );
    if (deleted) cubit.finishAccountDeletion();
  }

  @override
  SettingsCubit provideCubit() => widget.cubit;
}
