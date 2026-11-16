import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/time/clock.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import 'verify_email_view_model.dart';

/// S02a 輸入驗證碼（/login/verify?email=）
class VerifyEmailView extends ConsumerStatefulWidget {
  const VerifyEmailView({super.key, required this.email});

  final String email;

  @override
  ConsumerState<VerifyEmailView> createState() => _VerifyEmailViewState();
}

class _VerifyEmailViewState extends ConsumerState<VerifyEmailView> {
  final _code = TextEditingController();

  /// 重新寄送的倒數每秒更新一次
  Timer? _ticker;

  VerifyEmailViewModelProvider get _provider =>
      verifyEmailViewModelProvider(widget.email);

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
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    if (!VerifyEmailViewModel.isComplete(_code.text)) return;
    FocusScope.of(context).unfocus();
    ref.read(_provider.notifier).submit(_code.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(_provider);
    final now = ref.watch(clockProvider)();
    final waitSeconds =
        (state.resendAvailableAt.difference(now).inMilliseconds / 1000).ceil();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.verifyEmailTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(l10n.verifyEmailSentTo(widget.email)),
            const SizedBox(height: 24),
            TextField(
              key: const Key('verify.code'),
              controller: _code,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(
                  VerifyEmailViewModel.codeLength,
                ),
              ],
              autofillHints: const [AutofillHints.oneTimeCode],
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 8),
              // 輸入滿 6 位自動送出
              onChanged: (_) {
                setState(() {});
                _submit();
              },
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(labelText: l10n.verifyEmailCodeLabel),
            ),
            const SizedBox(height: 24),
            if (state.error case final error?)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  error.message(l10n),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            if (state.resent)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(l10n.verifyEmailResent),
              ),
            FilledButton(
              key: const Key('verify.submit'),
              onPressed:
                  state.isSubmitting ||
                      !VerifyEmailViewModel.isComplete(_code.text)
                  ? null
                  : _submit,
              child: state.isSubmitting
                  ? const ButtonSpinner()
                  : Text(l10n.verifyEmailButton),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('verify.resend'),
              onPressed: state.isResending || waitSeconds > 0
                  ? null
                  : ref.read(_provider.notifier).resend,
              child: Text(
                waitSeconds > 0
                    ? l10n.verifyEmailResendIn(waitSeconds)
                    : l10n.verifyEmailResend,
              ),
            ),
            TextButton(
              key: const Key('verify.back'),
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(l10n.verifyEmailBack),
            ),
          ],
        ),
      ),
    );
  }
}
