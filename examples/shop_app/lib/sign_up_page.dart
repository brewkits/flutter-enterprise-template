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
import 'package:shop_app/shop_api.dart';

const signUpPath = '/auth/sign-up';

class SignUpCubit extends BaseCubit<User> {
  SignUpCubit(this._api, this._sessions) : super();

  final ShopApi _api;
  final ISessionStarter _sessions;

  /// The shop's own call, then the base takes over: it stores the session
  /// and the router leaves this page.
  Future<void> signUp({required String name, required String email, required String password}) => requestResult(
    request: () async {
      final NewSession session;
      try {
        session = await _api.signUp(name: name.trim(), email: email.trim(), password: password);
      } on Object catch (e) {
        return Result.failure(failureFrom(e));
      }
      return _sessions.start(session);
    },
  );
}

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends BasePageState<SignUpPage, User, SignUpCubit> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  SignUpCubit provideCubit() => SignUpCubit(di<ShopApi>(), di<ISessionStarter>());

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_form.currentState?.validate() ?? false)) return;
    cubit.signUp(name: _name.text, email: _email.text, password: _password.text);
  }

  @override
  Widget buildContentState(BuildContext context, DataState<User> state) {
    final language = core_l10n.AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: const Text('Create an account')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            InputTextField(
              controller: _name,
              title: 'Name',
              validator: (value) => ValidationService.required(value).messageIn(language),
            ),
            const SizedBox(height: 16),
            InputTextField(
              controller: _email,
              title: language.emailAddress,
              keyboardType: TextInputType.emailAddress,
              validator: (value) => ValidationService.email(value).messageIn(language),
            ),
            const SizedBox(height: 16),
            InputTextField(
              controller: _password,
              title: language.password,
              obscureText: true,
              validator: (value) => ValidationService.password(value).messageIn(language),
            ),
            const SizedBox(height: 24),
            BaseButton(
              key: const Key('signUp.submit'),
              text: 'Create the account',
              isLoading: state == const DataState<User>.loading(),
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
