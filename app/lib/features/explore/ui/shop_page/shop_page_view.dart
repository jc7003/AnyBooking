import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/format/duration_text.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../shop/domain/service.dart';
import 'shop_page_view_model.dart';

/// C03 店家頁（/shops/:shopId）
class ShopPageView extends ConsumerWidget {
  const ShopPageView({super.key, required this.shopId});

  final String shopId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = shopPageViewModelProvider(shopId);
    final async = ref.watch(provider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(async.value?.shop.name ?? '')),
      body: switch (async) {
        AsyncData(:final value) => RefreshIndicator(
          onRefresh: () => ref.refresh(provider.future),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (value.coverUrl case final url?)
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  value.shop.name,
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              if (value.shop.description case final description?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(description),
                ),
              if (value.shop.address case final address?)
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(address),
                ),
              if (value.shop.phone case final phone?)
                ListTile(
                  leading: const Icon(Icons.phone_outlined),
                  title: Text(phone),
                ),
              if (value.conversationId case final conversationId?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: OutlinedButton.icon(
                    key: const Key('shop.message'),
                    onPressed: () => context.push(Routes.chat(conversationId)),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text(l10n.chatSendMessage),
                  ),
                ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  l10n.shopServicesHeader,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (value.services.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(l10n.shopNoServices),
                ),
              for (final service in value.services)
                _ServiceTile(
                  service: service,
                  onTap: () => context.push(
                    Routes.bookSlot(shopId, serviceId: service.id),
                  ),
                ),
            ],
          ),
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(provider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.service, required this.onTap});

  final Service service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final price = service.price;
    final description = service.description;
    return ListTile(
      key: Key('shop.service.${service.id}'),
      title: Text(service.name),
      subtitle: Text(
        [
          durationText(service.durationMinutes, l10n),
          if (price != null) l10n.priceTwd(price),
          ?description,
        ].join(' · '),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
