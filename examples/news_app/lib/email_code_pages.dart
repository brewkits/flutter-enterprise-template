import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_error/failure_mapper.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/l10n/localizations.dart' as core_l10n;
import 'package:flutter_base_core/services/validation_service.dart';
import 'package:flutter_base_ui/components/button/base_button.dart';
import 'package:flutter_base_ui/components/input_text_field.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';
import 'package:go_router/go_router.dart';
import 'package:news_app/news_api.dart';

const codePath = '/auth/code';

class EmailCubit extends BaseCubit<String> {
  EmailCubit(this._api) : super();

  final NewsApi _api;

  Future<void> sendCode(String email) => requestData(
    request: () async {
      await _api.sendCode(email);
      return email;
    },
  );
}

/// Mounted at `AppPageRoute.login`, where the base sends whoever must sign in.
class EmailPage extends StatefulWidget {
  const EmailPage({super.key});

  @override
  State<EmailPage> createState() => _EmailPageState();
}

class _EmailPageState extends BasePageState<EmailPage, String, EmailCubit> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  EmailCubit provideCubit() => EmailCubit(di<NewsApi>());

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  /// Pushed, not opened in its place: the page the reader wanted is kept
  /// while this one is underneath.
  @override
  void handleLoadDataSuccessState(String data) =>
      context.push(Uri(path: codePath, queryParameters: {'email': data}).toString());

  @override
  Widget buildContentState(BuildContext context, DataState<String> state) {
    final language = core_l10n.AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sign in'),
        leading: CloseButton(
          onPressed: () => context.canPop() ? context.pop() : context.go(AppPageRoute.home),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            InputTextField(
              controller: _email,
              title: language.emailAddress,
              keyboardType: TextInputType.emailAddress,
              validator: (value) => ValidationService.email(value).messageIn(language),
            ),
            const SizedBox(height: 24),
            BaseButton(
              key: const Key('email.submit'),
              text: 'Send me a code',
              isLoading: state == const DataState<String>.loading(),
              onPressed: () {
                if (_form.currentState?.validate() ?? false) cubit.sendCode(_email.text.trim());
              },
            ),
          ],
        ),
      ),
    );
  }
}

class CodeCubit extends BaseCubit<User> {
  CodeCubit(this._api, this._sessions) : super();

  final NewsApi _api;
  final ISessionStarter _sessions;

  Future<void> signIn(String email, String code) => requestResult(
    request: () async {
      final NewSession session;
      try {
        session = await _api.signIn(email, code);
      } on Object catch (e) {
        return Result.failure(failureFrom(e));
      }
      return _sessions.start(session);
    },
  );
}

class CodePage extends StatefulWidget {
  const CodePage({required this.email, super.key});

  final String email;

  @override
  State<CodePage> createState() => _CodePageState();
}

class _CodePageState extends BasePageState<CodePage, User, CodeCubit> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();

  @override
  CodeCubit provideCubit() => CodeCubit(di<NewsApi>(), di<ISessionStarter>());

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget buildContentState(BuildContext context, DataState<User> state) {
    final language = core_l10n.AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: const Text('Check your email')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('We sent a code to ${widget.email}. (The mock server sends none: it is 123456.)'),
            const SizedBox(height: 16),
            InputTextField(
              controller: _code,
              title: 'Code',
              keyboardType: TextInputType.number,
              validator: (value) => ValidationService.otp(value).messageIn(language),
            ),
            const SizedBox(height: 24),
            BaseButton(
              key: const Key('code.submit'),
              text: 'Sign in',
              isLoading: state == const DataState<User>.loading(),
              onPressed: () {
                if (_form.currentState?.validate() ?? false) cubit.signIn(widget.email, _code.text);
              },
            ),
          ],
        ),
      ),
    );
  }
}
