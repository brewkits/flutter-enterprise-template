import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:feature_auth/presentation/cubit/login_cubit.dart';
import 'package:flutter/material.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:flutter_base_core/l10n/localizations.dart' as core_l10n;
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:core_domain/constants/enum/api_code.dart';
import 'package:flutter_base_core/services/validation_service.dart';
import 'package:flutter_base_ui/components/button/base_button.dart';
import 'package:flutter_base_ui/components/input_text_field.dart';
import 'package:flutter_base_ui/components/app_logo.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({required this.cubit, this.onContinueAsGuest, this.footer, super.key});
  final LoginCubit cubit;

  /// Leaves this page without signing in. Null when the app has nothing to
  /// show to a guest.
  final VoidCallback? onContinueAsGuest;

  /// Shown under the form: the app's own way in or out, such as "Create an
  /// account" and "Forgot your password?".
  final WidgetBuilder? footer;

  @override
  State<StatefulWidget> createState() => _LoginPageState();
}

class _LoginPageState extends BasePageState<LoginPage, User, LoginCubit> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isBiometricAvailable = false;
  bool _hasSavedCredentials = false;
  List<SocialSignIn> _socialProviders = const [];

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
    _findSocialProviders();
  }

  Future<void> _findSocialProviders() async {
    final providers = await cubit.socialProviders;
    if (mounted && providers.isNotEmpty) setState(() => _socialProviders = providers);
  }

  Future<void> _checkBiometrics() async {
    final available = await cubit.isBiometricSupported;
    final hasCredentials = await cubit.hasBiometricToken;
    if (mounted) {
      setState(() {
        _isBiometricAvailable = available;
        _hasSavedCredentials = hasCredentials;
      });
    }
  }

  @override
  Widget buildContentState(BuildContext context, DataState<User> state) {
    Log.d('LoginPage: buildContentState called');
    final language = core_l10n.AppLocalizations.of(context)!;
    final loading = state.maybeWhen(loading: () => true, orElse: () => false);

    return Scaffold(
      body: GestureDetector(
        // Closes the keyboard; nothing to offer a screen reader.
        excludeFromSemantics: true,
        onTap: () {
          FocusScope.of(context).unfocus();
        },
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 20.ws, vertical: 32.hs),
              child: ConstrainedBox(
                // A phone fills the width; a tablet or desktop keeps a
                // readable column instead of a field stretched across.
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: EdgeInsets.all(28.ws),
                        child: _buildFormContent(language, loading),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormContent(
    core_l10n.AppLocalizations language,
    bool loading,
  ) {
    final text = Theme.of(context).textTheme;
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Inside the card: the logo image has a white background.
            _buildLogo(),
            SizedBox(height: 20.hs),
            Text(language.loginTitle, style: text.headlineSmall),
            SizedBox(height: 6.hs),
            Text(
              language.loginSubtitle,
              style: text.bodyMedium?.copyWith(
                color: context.theme.textTertiaryColor,
              ),
            ),
            SizedBox(height: 28.hs),
            _buildEmail(language),
            SizedBox(height: 18.hs),
            _buildPassword(language),
            SizedBox(height: 28.hs),
            _buildButtonLogin(language, loading),
            if (_socialProviders.isNotEmpty) ..._buildSocialButtons(language, loading),
            if (widget.footer case final footer?) ...[
              SizedBox(height: 16.hs),
              footer(context),
            ],
            if (widget.onContinueAsGuest case final leave?) ...[
              SizedBox(height: 8.hs),
              TextButton(
                key: const Key('login.guest'),
                onPressed: loading ? null : leave,
                child: Text(language.continueAsGuest),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: AppLogo(width: 104.ws, height: 56.hs),
    );
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      cubit.login(_emailController.text, _passwordController.text);
    }
  }

  Widget _buildEmail(core_l10n.AppLocalizations language) {
    return InputTextField(
      controller: _emailController,
      title: language.emailAddress,
      hintText: language.hintEmail,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      prefixIcon: const Icon(Icons.mail_outline, size: 20),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      // The same rules (ValidationService) as LoginUseCase, in the user's
      // language.
      validator: (value) => ValidationService.email(value).messageIn(language),
    );
  }

  Widget _buildPassword(core_l10n.AppLocalizations language) {
    return InputTextField(
      controller: _passwordController,
      title: language.password,
      hintText: language.hintPassword,
      obscureText: true,
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) => _submit(),
      prefixIcon: const Icon(Icons.lock_outline, size: 20),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      // Only presence at sign-in: the new-password policy
      // (ValidationService.password) would lock out older accounts.
      validator: (value) => ValidationService.required(
        value,
        code: ApiCode.passwordRequired,
      ).messageIn(language),
    );
  }

  Widget _buildButtonLogin(
    core_l10n.AppLocalizations language,
    bool loading,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BaseButton(
          key: const Key('login.submit'),
          text: language.login,
          isLoading: loading,
          onPressed: _submit,
        ),
        if (cubit.isBiometricLoginEnabled &&
            _isBiometricAvailable &&
            _hasSavedCredentials) ...[
          SizedBox(height: 16.hs),
          TextButton.icon(
            onPressed: () => cubit.biometricLogin(
              localizedReason: language.biometricAuthReason,
            ),
            icon: Icon(
              Icons.fingerprint,
              color: context.theme.primaryColor,
            ),
            label: Text(
              language.biometricLoginLabel,
              style: TextStyle(color: context.theme.primaryColor),
            ),
          ),
        ],
      ],
    );
  }

  /// All alike and none in front of the others, as Apple asks for next to
  /// other sign-ins.
  List<Widget> _buildSocialButtons(core_l10n.AppLocalizations language, bool loading) => [
    SizedBox(height: 20.hs),
    Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(language.orSignInWith, style: TextStyle(color: context.theme.textTertiaryColor)),
        ),
        const Expanded(child: Divider()),
      ],
    ),
    for (final provider in _socialProviders)
      Padding(
        padding: EdgeInsets.only(top: 12.hs),
        child: OutlinedButton.icon(
          key: Key('login.social.${provider.id}'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: loading ? null : () => cubit.socialLogin(provider),
          icon: SizedBox.square(dimension: 20, child: ExcludeSemantics(child: provider.logo(context))),
          label: Text(language.continueWith(provider.name)),
        ),
      ),
  ];

  @override
  LoginCubit provideCubit() => widget.cubit;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}
