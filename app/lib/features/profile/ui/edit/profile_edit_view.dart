import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../profile_avatar.dart';
import 'profile_edit_view_model.dart';

/// S10 個人資料（/settings/profile）
class ProfileEditView extends ConsumerWidget {
  const ProfileEditView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(profileEditViewModelProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsProfile)),
      body: switch (async) {
        AsyncData(:final value) => _ProfileForm(initial: value),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(profileEditViewModelProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.initial});

  /// 只用來帶入輸入框的初始值
  final ProfileEditState initial;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final _name = TextEditingController(
    text: widget.initial.profile.displayName,
  );
  late final _phone = TextEditingController(
    text: widget.initial.profile.phone ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  ProfileEditViewModel get _viewModel =>
      ref.read(profileEditViewModelProvider.notifier);

  Future<void> _pickAvatar() async {
    // 大頭貼只會小尺寸顯示，縮到最長邊 512px（docs/09 §3.11）
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final dot = file.name.lastIndexOf('.');
    final ext = dot < 0 ? 'jpg' : file.name.substring(dot + 1);
    await _viewModel.uploadAvatar(bytes, ext);
  }

  void _save() {
    FocusScope.of(context).unfocus();
    _viewModel.save(name: _name.text, phone: _phone.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    ref.listen(profileEditViewModelProvider, (previous, next) {
      final before = previous?.value?.savedCount ?? 0;
      if ((next.value?.savedCount ?? 0) > before) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.saved)));
      }
    });
    final state = ref.watch(profileEditViewModelProvider).value;
    if (state == null) return const SizedBox.shrink();
    final avatarPath = state.profile.avatarPath;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              ProfileAvatar(
                key: const Key('profile.avatar'),
                name: state.profile.displayName,
                imageUrl: avatarPath == null
                    ? null
                    : _viewModel.avatarUrl(avatarPath),
                radius: 48,
              ),
              if (state.isUploading) const CircularProgressIndicator(),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              key: const Key('profile.changeAvatar'),
              onPressed: state.isUploading ? null : _pickAvatar,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(l10n.profileAvatarChange),
            ),
            if (avatarPath != null)
              TextButton(
                key: const Key('profile.removeAvatar'),
                onPressed: state.isUploading ? null : _viewModel.removeAvatar,
                child: Text(l10n.profileAvatarRemove),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('profile.name'),
          controller: _name,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: l10n.profileNameLabel,
            errorText: state.nameMissing ? l10n.profileNameRequired : null,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('profile.phone'),
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: l10n.profilePhoneLabel),
        ),
        const SizedBox(height: 12),
        if (state.email case final email?)
          ListTile(
            key: const Key('profile.email'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.mail_outline),
            title: Text(l10n.profileEmailLabel),
            subtitle: Text(email),
          ),
        if (state.error case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              error.message(l10n),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('profile.save'),
          onPressed: state.isSaving ? null : _save,
          child: state.isSaving ? const ButtonSpinner() : Text(l10n.save),
        ),
      ],
    );
  }
}
