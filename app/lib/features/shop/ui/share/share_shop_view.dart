import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import 'share_shop_view_model.dart';

/// M11 分享店家（/merchant/share，docs/09 §3.14）
class ShareShopView extends ConsumerStatefulWidget {
  const ShareShopView({super.key});

  @override
  ConsumerState<ShareShopView> createState() => _ShareShopViewState();
}

class _ShareShopViewState extends ConsumerState<ShareShopView> {
  /// QR Code 卡片：[分享圖片]、[儲存圖片] 輸出的就是這個區塊
  final _cardKey = GlobalKey();
  bool _busy = false;

  /// 把 QR Code 卡片轉成 PNG
  Future<Uint8List?> _capture() async {
    final boundary =
        _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  Future<void> _withImage(Future<void> Function(Uint8List png) action) async {
    setState(() => _busy = true);
    try {
      final png = await _capture();
      if (png != null) await action(png);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final provider = shareShopViewModelProvider;
    final viewModel = ref.read(provider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.shareShopTitle)),
      body: switch (ref.watch(provider)) {
        AsyncData(:final value) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!value.shop.isPublished) ...[
              Card(
                key: const Key('shareShop.unpublished'),
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(l10n.shareShopUnpublished),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Center(
              child: RepaintBoundary(
                key: _cardKey,
                child: _QrCard(name: value.shop.name, link: value.link),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SelectableText(
                    value.link,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                TextButton.icon(
                  key: const Key('shareShop.copy'),
                  icon: const Icon(Icons.copy, size: 18),
                  label: Text(l10n.shareShopCopy),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: value.link));
                    if (mounted) _snack(l10n.shareShopCopied);
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('shareShop.shareLink'),
              icon: const Icon(Icons.share),
              label: Text(l10n.shareShopShareLink),
              onPressed: () => viewModel.shareLink(
                l10n.shareShopMessage(value.shop.name, value.link),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('shareShop.shareImage'),
              icon: const Icon(Icons.image_outlined),
              label: Text(l10n.shareShopShareImage),
              onPressed: _busy ? null : () => _withImage(viewModel.shareImage),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('shareShop.saveImage'),
              icon: _busy
                  ? const ButtonSpinner()
                  : const Icon(Icons.download_outlined),
              label: Text(l10n.shareShopSaveImage),
              onPressed: _busy
                  ? null
                  : () => _withImage((png) async {
                      final saved = await viewModel.saveImage(png);
                      if (mounted) {
                        _snack(
                          saved
                              ? l10n.shareShopSaved
                              : l10n.shareShopSaveFailed,
                        );
                      }
                    }),
            ),
          ],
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

/// 輸出成圖片的卡片：固定白底黑字，不跟著深色模式變化
class _QrCard extends StatelessWidget {
  const _QrCard({required this.name, required this.link});

  final String name;
  final String link;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const ink = Color(0xFF1F1F1F);
    return Container(
      width: 300,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ink,
              fontSize: 22,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          QrImageView(
            key: const Key('shareShop.qr'),
            data: link,
            size: 220,
            padding: EdgeInsets.zero,
            backgroundColor: Colors.white,
            errorCorrectionLevel: QrErrorCorrectLevel.M,
            semanticsLabel: link,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.shareShopCardCaption,
            textAlign: TextAlign.center,
            style: const TextStyle(color: ink, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            link.replaceFirst('https://', ''),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF616161), fontSize: 12),
          ),
        ],
      ),
    );
  }
}
