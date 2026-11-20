import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../core/input/email_input.dart';
import '../../../../core/time/clock.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../verify_email/verify_email_view_model.dart';
import 'reset_password_view_model.dart';

/// S02b 忘記密碼（/login/reset-password?email=）
class ResetPasswordView extends ConsumerStatefulWidget {
  const ResetPasswordView({super.key, this.initialEmail = ''});

  /// S02 已輸入的 Email
  final String initialEmail;

  @override
  ConsumerState<ResetPasswordView> createState() => _ResetPasswordViewState();
}

class _ResetPasswordViewState extends ConsumerState<ResetPasswordView> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _password = TextEditingController();

  /// 重新寄送的倒數每秒更新一次
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  ResetPasswordViewModel get _viewModel =>
      ref.read(resetPasswordViewModelProvider.notifier);

  void _sendCode() {
    FocusScope.of(context).unfocus();
    _viewModel.sendCode(_email.text);
  }

  Future<void> _submit() async {
    if (!VerifyEmailViewModel.isComplete(_code.text)) return;
    FocusScope.of(context).unfocus();
    final l10n = AppLocalizations.of(context);
    // 成功會登入並離開此畫面，先取得 App 層級的 ScaffoldMessenger 顯示結果
    final messenger = ScaffoldMessenger.of(context);
    final error = await _viewModel.submit(
      code: _code.text,
      newPassword: _password.text,
    );
    if (error == null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.resetPasswordDone)));
    } else if (!mounted && error != AppErrorCode.samePassword) {
      // 驗證成功（已登入）但更新密碼失敗：畫面已離開，用提示告知
      messenger.showSnackBar(SnackBar(content: Text(error.message(l10n))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(resetPasswordViewModelProvider);
    final isCodeStep = state.step == ResetPasswordStep.code;

    final children = isCodeStep
        ? _codeStep(state, l10n)
        : [
            Text(l10n.resetPasswordIntro),
            const SizedBox(height: 16),
            TextField(
              key: const Key('reset.email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              inputFormatters: emailInputFormatters,
              autocorrect: false,
              enableSuggestions: false,
              autofillHints: const [AutofillHints.email],
              onSubmitted: (_) => _sendCode(),
              decoration: InputDecoration(
                labelText: l10n.emailLabel,
                errorText: state.emailInvalid ? l10n.emailInvalid : null,
              ),
            ),
          ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.resetPasswordTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            ...children,
            const SizedBox(height: 24),
            if (state.error case final error?)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  error.message(l10n),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            if (isCodeStep && state.resent)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(l10n.verifyEmailResent),
              ),
            if (isCodeStep)
              ..._codeActions(state, l10n)
            else
              FilledButton(
                key: const Key('reset.send'),
                onPressed: state.isSending ? null : _sendCode,
                child: state.isSending
                    ? const ButtonSpinner()
                    : Text(l10n.resetPasswordSend),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _codeStep(ResetPasswordState state, AppLocalizations l10n) => [
    Text(l10n.resetPasswordSentTo(state.email)),
    const SizedBox(height: 16),
    TextField(
      key: const Key('reset.code'),
      controller: _code,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(VerifyEmailViewModel.codeLength),
      ],
      autofillHints: const [AutofillHints.oneTimeCode],
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: l10n.verifyEmailCodeLabel),
    ),
    const SizedBox(height: 16),
    TextField(
      key: const Key('reset.password'),
      controller: _password,
      obscureText: true,
      autofillHints: const [AutofillHints.newPassword],
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        labelText: l10n.resetPasswordNewLabel,
        errorText: state.passwordTooShort ? l10n.passwordTooShort : null,
      ),
    ),
  ];

  List<Widget> _codeActions(ResetPasswordState state, AppLocalizations l10n) {
    final now = ref.watch(clockProvider)();
    final at = state.resendAvailableAt;
    final waitSeconds = at == null
        ? 0
        : (at.difference(now).inMilliseconds / 1000).ceil();
    return [
      FilledButton(
        key: const Key('reset.submit'),
        onPressed:
            state.isSubmitting || !VerifyEmailViewModel.isComplete(_code.text)
            ? null
            : _submit,
        child: state.isSubmitting
            ? const ButtonSpinner()
            : Text(l10n.resetPasswordSubmit),
      ),
      const SizedBox(height: 8),
      TextButton(
        key: const Key('reset.resend'),
        onPressed: state.isSending || waitSeconds > 0
            ? null
            : _viewModel.resend,
        child: Text(
          waitSeconds > 0
              ? l10n.verifyEmailResendIn(waitSeconds)
              : l10n.verifyEmailResend,
        ),
      ),
      TextButton(
        key: const Key('reset.editEmail'),
        onPressed: state.isSubmitting
            ? null
            : () {
                _code.clear();
                _password.clear();
                _viewModel.editEmail();
              },
        child: Text(l10n.resetPasswordEditEmail),
      ),
    ];
  }
}
