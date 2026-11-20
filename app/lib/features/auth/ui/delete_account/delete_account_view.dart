import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/time/clock.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../verify_email/verify_email_view_model.dart';
import 'delete_account_view_model.dart';

/// S09 刪除帳號（/settings/delete-account）
class DeleteAccountView extends ConsumerStatefulWidget {
  const DeleteAccountView({super.key});

  @override
  ConsumerState<DeleteAccountView> createState() => _DeleteAccountViewState();
}

class _DeleteAccountViewState extends ConsumerState<DeleteAccountView> {
  final _code = TextEditingController();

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
    _code.dispose();
    super.dispose();
  }

  DeleteAccountViewModel get _viewModel =>
      ref.read(deleteAccountViewModelProvider.notifier);

  Future<void> _delete() async {
    FocusScope.of(context).unfocus();
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteAccountConfirmTitle),
        content: Text(l10n.deleteAccountConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('deleteAccount.confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.deleteAccountButton),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || !mounted) return;
    // 成功會登出並離開此畫面，先取得 App 層級的 ScaffoldMessenger 顯示結果
    final messenger = ScaffoldMessenger.of(context);
    if (await _viewModel.deleteAccount(_code.text)) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.deleteAccountDone)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(deleteAccountViewModelProvider);
    final now = ref.watch(clockProvider)();
    final at = state.resendAvailableAt;
    final waitSeconds = at == null
        ? 0
        : (at.difference(now).inMilliseconds / 1000).ceil();
    final canDelete =
        !state.isDeleting &&
        (state.codeVerified || VerifyEmailViewModel.isComplete(_code.text));

    return PopScope(
      // 刪除進行中不能離開畫面
      canPop: !state.isDeleting,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.settingsDeleteAccount)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                l10n.deleteAccountWarningTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              const SizedBox(height: 8),
              Text(l10n.deleteAccountWarning),
              const Divider(height: 32),
              Text(l10n.deleteAccountCodeHint(state.email ?? '')),
              const SizedBox(height: 16),
              if (!state.codeSent)
                FilledButton(
                  key: const Key('deleteAccount.send'),
                  onPressed: state.isSending ? null : _viewModel.sendCode,
                  child: state.isSending
                      ? const ButtonSpinner()
                      : Text(l10n.resetPasswordSend),
                )
              else ...[
                TextField(
                  key: const Key('deleteAccount.code'),
                  controller: _code,
                  enabled: !state.isDeleting && !state.codeVerified,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(
                      VerifyEmailViewModel.codeLength,
                    ),
                  ],
                  autofillHints: const [AutofillHints.oneTimeCode],
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: l10n.verifyEmailCodeLabel,
                  ),
                ),
                const SizedBox(height: 16),
                if (state.error case final error?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      error.message(l10n),
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                FilledButton(
                  key: const Key('deleteAccount.delete'),
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                  ),
                  onPressed: canDelete ? _delete : null,
                  child: state.isDeleting
                      ? const ButtonSpinner()
                      : Text(l10n.deleteAccountButton),
                ),
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('deleteAccount.resend'),
                  onPressed:
                      state.isSending || state.isDeleting || waitSeconds > 0
                      ? null
                      : () {
                          _code.clear();
                          _viewModel.sendCode();
                        },
                  child: Text(
                    waitSeconds > 0
                        ? l10n.verifyEmailResendIn(waitSeconds)
                        : l10n.verifyEmailResend,
                  ),
                ),
              ],
              if (!state.codeSent && state.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    state.error!.message(l10n),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
