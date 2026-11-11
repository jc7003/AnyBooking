import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/profile_repository.dart';
import 'onboarding_profile_view_model.dart';

/// S03 建立個人資料（/onboarding/profile）
class OnboardingProfileView extends ConsumerStatefulWidget {
  const OnboardingProfileView({super.key});

  @override
  ConsumerState<OnboardingProfileView> createState() =>
      _OnboardingProfileViewState();
}

class _OnboardingProfileViewState extends ConsumerState<OnboardingProfileView> {
  late final TextEditingController _name;
  late final TextEditingController _phone;

  @override
  void initState() {
    super.initState();
    // 帶入目前的資料（例如 Google 名稱）
    final profile = ref.read(myProfileProvider).value;
    _name = TextEditingController(text: profile?.displayName ?? '');
    _phone = TextEditingController(text: profile?.phone ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    ref
        .read(onboardingProfileViewModelProvider.notifier)
        .submit(name: _name.text, phone: _phone.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(onboardingProfileViewModelProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.onboardingTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(l10n.onboardingIntro),
            const SizedBox(height: 24),
            TextField(
              key: const Key('onboarding.name'),
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: l10n.profileNameLabel,
                errorText: state.nameMissing ? l10n.profileNameRequired : null,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('onboarding.phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(labelText: l10n.profilePhoneLabel),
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
              key: const Key('onboarding.submit'),
              onPressed: state.isSubmitting ? null : _submit,
              child: state.isSubmitting
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.onboardingSubmit),
            ),
          ],
        ),
      ),
    );
  }
}
