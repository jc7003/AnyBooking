import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/format/duration_text.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/service.dart';
import 'service_form_sheet.dart';
import 'services_view_model.dart';

/// M06 服務項目（/merchant/services）
class ServicesView extends StatelessWidget {
  const ServicesView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).merchantServicesTitle),
      ),
      body: const SafeArea(child: ServicesEditor()),
    );
  }
}

/// 服務列表與「新增服務」按鈕；M06 與 M01 引導流程共用
class ServicesEditor extends ConsumerWidget {
  const ServicesEditor({super.key});

  Future<void> _openForm(BuildContext context, ServiceDraft draft) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => ServiceFormSheet(initial: draft),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(servicesViewModelProvider);

    return switch (async) {
      AsyncData(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (value.error case final error?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                error.message(l10n),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: value.services.isEmpty
                ? Center(child: Text(l10n.servicesEmpty))
                : ReorderableListView(
                    header: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        l10n.serviceReorderHint,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    onReorderItem: ref
                        .read(servicesViewModelProvider.notifier)
                        .reorder,
                    children: [
                      for (final service in value.services)
                        _ServiceTile(
                          key: ValueKey(service.id),
                          service: service,
                          onTap: () => _openForm(
                            context,
                            ServiceDraft.fromService(service),
                          ),
                        ),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton.icon(
              key: const Key('services.add'),
              onPressed: value.isBusy
                  ? null
                  : () => _openForm(context, const ServiceDraft()),
              icon: const Icon(Icons.add),
              label: Text(l10n.servicesAdd),
            ),
          ),
        ],
      ),
      AsyncError(:final error) => LoadErrorView(
        error: error,
        onRetry: () => ref.invalidate(servicesViewModelProvider),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({super.key, required this.service, required this.onTap});

  final Service service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final price = service.price;
    final subtitle = [
      durationText(service.durationMinutes, l10n),
      if (price != null) l10n.priceTwd(price),
      if (!service.isActive) l10n.serviceInactive,
    ].join(' · ');
    return ListTile(
      title: Text(service.name),
      subtitle: Text(subtitle),
      enabled: true,
      textColor: service.isActive ? null : Theme.of(context).disabledColor,
      trailing: const Icon(Icons.drag_handle),
      onTap: onTap,
    );
  }
}
