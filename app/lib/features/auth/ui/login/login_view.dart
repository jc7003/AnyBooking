import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/input/email_input.dart';
import '../../../../l10n/app_localizations.dart';
import 'login_view_model.dart';

/// S02 登入（/login）
class LoginView extends ConsumerStatefulWidget {
  const LoginView({super.key});

  @override
  ConsumerState<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends ConsumerState<LoginView> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    ref
        .read(loginViewModelProvider.notifier)
        .submit(email: _email.text, password: _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(loginViewModelProvider);
    ref.listen(loginViewModelProvider.select((s) => s.verifyEmail), (_, email) {
      if (email == null) return;
      ref.read(loginViewModelProvider.notifier).verificationOpened();
      context.push(Routes.verifyEmail(email));
    });
    final isSignIn = state.mode == LoginMode.signIn;

    String? fieldText(LoginFieldError? error) => switch (error) {
      LoginFieldError.emailInvalid => l10n.emailInvalid,
      LoginFieldError.passwordTooShort => l10n.passwordTooShort,
      null => null,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(isSignIn ? l10n.loginTitle : l10n.signUpTitle),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextField(
              key: const Key('login.email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              inputFormatters: emailInputFormatters,
              autocorrect: false,
              enableSuggestions: false,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: l10n.emailLabel,
                errorText: fieldText(state.emailError),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('login.password'),
              controller: _password,
              obscureText: true,
              autofillHints: [
                isSignIn ? AutofillHints.password : AutofillHints.newPassword,
              ],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: l10n.passwordLabel,
                errorText: fieldText(state.passwordError),
              ),
            ),
            const SizedBox(height: 24),
            if (state.error case final error?)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  error.message(l10n),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            FilledButton(
              key: const Key('login.submit'),
              onPressed: state.isSubmitting ? null : _submit,
              child: state.isSubmitting
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(isSignIn ? l10n.loginButton : l10n.signUpButton),
            ),
            if (isSignIn)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const Key('login.forgotPassword'),
                  onPressed: state.isSubmitting
                      ? null
                      : () => context.push(
                          Routes.resetPassword(_email.text.trim()),
                        ),
                  child: Text(l10n.loginForgotPassword),
                ),
              ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: state.isSubmitting
                  ? null
                  : ref.read(loginViewModelProvider.notifier).toggleMode,
              child: Text(isSignIn ? l10n.switchToSignUp : l10n.switchToSignIn),
            ),
            if (state.googleAvailable) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(l10n.loginOr),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const Key('login.google'),
                onPressed: state.isSubmitting
                    ? null
                    : ref
                          .read(loginViewModelProvider.notifier)
                          .signInWithGoogle,
                icon: const Icon(Icons.account_circle_outlined),
                label: Text(l10n.loginWithGoogle),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
