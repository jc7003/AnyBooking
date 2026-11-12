import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../l10n/app_localizations.dart';
import 'merchant_setup_view_model.dart';

/// M01 建立店家（/merchant/setup）：店名 → 服務 → 營業時間 → 預約規則 → 公開。
class MerchantSetupView extends ConsumerStatefulWidget {
  const MerchantSetupView({super.key, required this.onCompleted});

  /// 流程結束後的導向（由路由決定）
  final VoidCallback onCompleted;

  @override
  ConsumerState<MerchantSetupView> createState() => _MerchantSetupViewState();
}

class _MerchantSetupViewState extends ConsumerState<MerchantSetupView> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  MerchantSetupViewModel get _viewModel =>
      ref.read(merchantSetupViewModelProvider.notifier);

  void _submitName() {
    FocusScope.of(context).unfocus();
    _viewModel.submitName(_name.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.listen(merchantSetupViewModelProvider, (previous, next) {
      final wasCompleted = previous?.value?.completed ?? false;
      if (!wasCompleted && (next.value?.completed ?? false)) {
        widget.onCompleted();
      }
    });
    final async = ref.watch(merchantSetupViewModelProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.setupTitle)),
      body: SafeArea(
        child: switch (async) {
          AsyncData(:final value) => _buildStep(context, value),
          AsyncError(:final error) => _LoadError(
            error: error,
            onRetry: () => ref.invalidate(merchantSetupViewModelProvider),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  Widget _buildStep(BuildContext context, MerchantSetupState state) {
    final l10n = AppLocalizations.of(context);
    final total = SetupStep.values.length;
    final (title, content) = switch (state.step) {
      SetupStep.name => (l10n.setupNameTitle, _nameStep(context, state)),
      SetupStep.services => (l10n.setupServicesTitle, _placeholder(context)),
      SetupStep.hours => (l10n.setupHoursTitle, _placeholder(context)),
      SetupStep.rules => (l10n.setupRulesTitle, _placeholder(context)),
      SetupStep.publish => (
        l10n.setupPublishTitle,
        _publishStep(context, state),
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(value: (state.step.index + 1) / total),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.setupStepLabel(state.step.index + 1, total),
                style: Theme.of(context).textTheme.labelMedium,
              ),
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
            ],
          ),
        ),
        Expanded(child: content),
        if (state.error case final error?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Text(
              error.message(l10n),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        _bottomBar(context, state),
      ],
    );
  }

  Widget _nameStep(BuildContext context, MerchantSetupState state) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      children: [
        Text(l10n.setupNameIntro),
        const SizedBox(height: 16),
        TextField(
          key: const Key('setup.name'),
          controller: _name,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submitName(),
          decoration: InputDecoration(
            labelText: l10n.shopNameLabel,
            errorText: state.nameMissing ? l10n.shopNameRequired : null,
          ),
        ),
      ],
    );
  }

  /// 服務／營業時間／規則的編輯元件在 M3.3～M3.5 嵌入
  Widget _placeholder(BuildContext context) =>
      Center(child: Text(AppLocalizations.of(context).comingSoon));

  Widget _publishStep(BuildContext context, MerchantSetupState state) {
    final l10n = AppLocalizations.of(context);
    final progress = state.progress;
    Widget check(bool ok, String label) => ListTile(
      leading: Icon(
        ok ? Icons.check_circle : Icons.radio_button_unchecked,
        color: ok ? Theme.of(context).colorScheme.primary : null,
      ),
      title: Text(label),
    );

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(l10n.setupPublishIntro),
        ),
        const SizedBox(height: 8),
        if (progress == null)
          const Center(child: CircularProgressIndicator())
        else ...[
          check(progress.hasActiveService, l10n.setupPublishNeedService),
          check(progress.hasBusinessHours, l10n.setupPublishNeedHours),
        ],
      ],
    );
  }

  Widget _bottomBar(BuildContext context, MerchantSetupState state) {
    final l10n = AppLocalizations.of(context);
    final busy = state.isSubmitting;
    final canGoBack = state.step.index > SetupStep.services.index;

    final Widget primary = switch (state.step) {
      SetupStep.name => FilledButton(
        key: const Key('setup.submitName'),
        onPressed: busy ? null : _submitName,
        child: busy ? const _Spinner() : Text(l10n.next),
      ),
      SetupStep.publish => FilledButton(
        key: const Key('setup.publish'),
        onPressed: busy || !(state.progress?.canPublish ?? false)
            ? null
            : _viewModel.publish,
        child: busy ? const _Spinner() : Text(l10n.setupPublishButton),
      ),
      _ => FilledButton(
        key: const Key('setup.next'),
        onPressed: busy ? null : _viewModel.next,
        child: Text(l10n.next),
      ),
    };

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.step == SetupStep.rules)
            TextButton(
              key: const Key('setup.skipRules'),
              onPressed: busy ? null : _viewModel.next,
              child: Text(l10n.setupRulesSkip),
            ),
          if (state.step == SetupStep.publish)
            TextButton(
              key: const Key('setup.publishLater'),
              onPressed: busy ? null : _viewModel.publishLater,
              child: Text(l10n.setupPublishLater),
            ),
          Row(
            children: [
              if (canGoBack)
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : _viewModel.back,
                    child: Text(l10n.back),
                  ),
                ),
              if (canGoBack) const SizedBox(width: 12),
              Expanded(child: primary),
            ],
          ),
        ],
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 20,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(AppException.from(error).code.message(l10n)),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: Text(l10n.retry)),
        ],
      ),
    );
  }
}
