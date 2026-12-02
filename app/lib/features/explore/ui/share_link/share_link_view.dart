import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/pending_route.dart';
import '../../../../app/routes.dart';
import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import 'share_link_view_model.dart';

/// 分享連結 /s/:shareCode（docs/09 §4.3）。
/// 找到店家 → 回到首頁並開啟 C03 店家頁（返回時回到首頁）；找不到 → 提示與 [回到首頁]。
class ShareLinkView extends ConsumerWidget {
  const ShareLinkView({super.key, required this.shareCode});

  final String shareCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = shareLinkViewModelProvider(shareCode);

    ref.listen(provider, (_, next) {
      if (next case AsyncData(:final value)) {
        // 店家頁在分頁外，先回到首頁再由 PushHandler 開啟，返回時才會回到首頁
        ref.read(pendingRouteProvider).target = Routes.shop(value);
        context.go(Routes.home);
      }
    });

    return Scaffold(
      appBar: AppBar(),
      body: switch (ref.watch(provider)) {
        AsyncError(:final error)
            when AppException.from(error).code == AppErrorCode.notFound =>
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.shareLinkNotFoundTitle,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.shareLinkNotFoundMessage,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const Key('shareLink.home'),
                    onPressed: () => context.go(Routes.home),
                    child: Text(l10n.shareLinkGoHome),
                  ),
                ],
              ),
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
