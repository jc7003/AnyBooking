import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import 'shop_profile_view_model.dart';

/// M05 店家資料（/merchant/profile）
class ShopProfileView extends ConsumerWidget {
  const ShopProfileView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(shopProfileViewModelProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.shopProfileTitle)),
      body: switch (async) {
        AsyncData(:final value) => _ShopProfileForm(initial: value),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(shopProfileViewModelProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _ShopProfileForm extends ConsumerStatefulWidget {
  const _ShopProfileForm({required this.initial});

  /// 只用來帶入輸入框的初始值
  final ShopProfileState initial;

  @override
  ConsumerState<_ShopProfileForm> createState() => _ShopProfileFormState();
}

class _ShopProfileFormState extends ConsumerState<_ShopProfileForm> {
  late final _name = TextEditingController(text: widget.initial.shop.name);
  late final _description = TextEditingController(
    text: widget.initial.shop.description ?? '',
  );
  late final _address = TextEditingController(
    text: widget.initial.shop.address ?? '',
  );
  late final _phone = TextEditingController(
    text: widget.initial.shop.phone ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _address.dispose();
    _phone.dispose();
    super.dispose();
  }

  ShopProfileViewModel get _viewModel =>
      ref.read(shopProfileViewModelProvider.notifier);

  Future<void> _pickCover() async {
    // 上傳前縮到最長邊 1600px（docs/03 §7.2）
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final dot = file.name.lastIndexOf('.');
    final ext = dot < 0 ? 'jpg' : file.name.substring(dot + 1);
    await _viewModel.uploadCover(bytes, ext);
  }

  void _save() {
    FocusScope.of(context).unfocus();
    _viewModel.save(
      name: _name.text,
      description: _description.text,
      address: _address.text,
      phone: _phone.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.listen(shopProfileViewModelProvider, (previous, next) {
      final before = previous?.value?.savedCount ?? 0;
      if ((next.value?.savedCount ?? 0) > before) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.saved)));
      }
    });
    final state = ref.watch(shopProfileViewModelProvider).value;
    if (state == null) return const SizedBox.shrink();
    final coverPath = state.shop.coverPath;
    final blocked = state.publishBlockedBy;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (coverPath != null)
                  Image.network(
                    _viewModel.coverUrl(coverPath),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.broken_image_outlined),
                  )
                else
                  ColoredBox(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    child: const Icon(Icons.storefront_outlined, size: 48),
                  ),
                if (state.isUploading)
                  const ColoredBox(
                    color: Colors.black38,
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const Key('shopProfile.cover'),
            onPressed: state.isUploading ? null : _pickCover,
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(
              coverPath == null ? l10n.shopCoverAdd : l10n.shopCoverChange,
            ),
          ),
        ),
        TextField(
          key: const Key('shopProfile.name'),
          controller: _name,
          decoration: InputDecoration(
            labelText: l10n.shopNameLabel,
            errorText: state.nameMissing ? l10n.shopNameRequired : null,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _description,
          minLines: 2,
          maxLines: 5,
          decoration: InputDecoration(labelText: l10n.shopDescriptionLabel),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _address,
          decoration: InputDecoration(labelText: l10n.shopAddressLabel),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: l10n.shopPhoneLabel),
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          key: const Key('shopProfile.published'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.shopPublishedLabel),
          subtitle: Text(l10n.shopPublishedHint),
          value: state.shop.isPublished,
          onChanged: state.isSaving ? null : _viewModel.setPublished,
        ),
        if (blocked != null)
          Text(
            [
              l10n.shopPublishBlocked,
              if (!blocked.hasActiveService) '・${l10n.setupPublishNeedService}',
              if (!blocked.hasBusinessHours) '・${l10n.setupPublishNeedHours}',
            ].join('\n'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (state.error case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              error.message(l10n),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('shopProfile.save'),
          onPressed: state.isSaving ? null : _save,
          child: state.isSaving ? const ButtonSpinner() : Text(l10n.save),
        ),
      ],
    );
  }
}
