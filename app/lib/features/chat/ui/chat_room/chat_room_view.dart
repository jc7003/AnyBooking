import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../core/format/date_text.dart';
import '../../../../core/time/shop_time.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/chat_message.dart';
import '../report_dialog.dart';
import '../hide_conversation_dialog.dart';
import 'chat_room_view_model.dart';

/// S06 聊天室（/chats/:conversationId，docs/08 §1.7）
class ChatRoomView extends ConsumerStatefulWidget {
  const ChatRoomView({super.key, required this.conversationId});

  final String conversationId;

  @override
  ConsumerState<ChatRoomView> createState() => _ChatRoomViewState();
}

class _ChatRoomViewState extends ConsumerState<ChatRoomView> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  late final AppLifecycleListener _lifecycle;

  ChatRoomViewModelProvider get _provider =>
      chatRoomViewModelProvider(widget.conversationId);
  ChatRoomViewModel get _viewModel => ref.read(_provider.notifier);

  @override
  void initState() {
    super.initState();
    // 回到前景：補上背景時收到的訊息並標為已讀
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(_viewModel.refresh()),
    );
    // 清單是反向的（最新在底部），捲到「最大」就是最上方
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
        unawaited(_viewModel.loadOlder());
      }
    });
    _input.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (await _viewModel.send(_input.text)) _input.clear();
  }

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _report({int? messageId}) async {
    final reason = await showReportDialog(context);
    if (reason == null || !mounted) return;
    final ok = messageId == null
        ? await _viewModel.reportCounterpart(reason)
        : await _viewModel.reportMessage(messageId, reason);
    if (ok && mounted) _toast(AppLocalizations.of(context).reportDone);
  }

  Future<void> _block() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.blockConfirmTitle),
        content: Text(l10n.blockConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('block.confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.blockConfirm),
          ),
        ],
      ),
    );
    if (confirmed == true) await _viewModel.setBlocked(true);
  }

  /// 移除對話後回到對話列表（docs/08 §1.8）
  Future<void> _hide(ChatRoomState state) async {
    final confirmed = await confirmHideConversation(
      context,
      partyDeleted: state.conversation.isPartyDeleted,
    );
    if (!confirmed || !mounted) return;
    // 先取得 messenger：返回列表後這個畫面就不在了
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).chatHidden;
    if (!await _viewModel.hide() || !mounted) return;
    context.go(Routes.chats);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  /// ⋮ 選單（docs/09 §3.7）
  Widget _menu(ChatRoomState state, AppLocalizations l10n) {
    final shopId = state.conversation.shopId;
    return PopupMenuButton<VoidCallback>(
      key: const Key('chat.menu'),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (state.asMerchant) ...[
          if (state.isBlocked)
            PopupMenuItem(
              key: const Key('chat.menu.unblock'),
              value: () => _viewModel.setBlocked(false),
              child: Text(l10n.chatMenuUnblock),
            )
          else
            PopupMenuItem(
              key: const Key('chat.menu.block'),
              value: _block,
              child: Text(l10n.chatMenuBlock),
            ),
          PopupMenuItem(
            key: const Key('chat.menu.report'),
            value: _report,
            child: Text(l10n.chatMenuReportCustomer),
          ),
          _hideItem(state, l10n),
        ] else ...[
          PopupMenuItem(
            key: const Key('chat.menu.shop'),
            value: () => context.push(Routes.shop(shopId)),
            child: Text(l10n.chatMenuShopInfo),
          ),
          PopupMenuItem(
            key: const Key('chat.menu.report'),
            value: _report,
            child: Text(l10n.chatMenuReportShop),
          ),
          _hideItem(state, l10n),
        ],
      ],
    );
  }

  PopupMenuItem<VoidCallback> _hideItem(
    ChatRoomState state,
    AppLocalizations l10n,
  ) => PopupMenuItem(
    key: const Key('chat.menu.hide'),
    value: () => _hide(state),
    child: Text(l10n.chatMenuHide),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(_provider);
    final value = async.value;
    final title = value == null
        ? ''
        : value.title ??
              (value.asMerchant ? l10n.customerUnknown : l10n.chatShopUnknown);

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [if (value != null) _menu(value, l10n)],
      ),
      body: switch (async) {
        AsyncValue(value: final state?) => SafeArea(
          child: Column(
            children: [
              if (state.conversation.isPartyDeleted)
                Container(
                  key: const Key('chat.partyDeletedBanner'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Text(l10n.chatPartyDeletedBanner),
                )
              else if (state.isBlocked)
                Container(
                  key: const Key('chat.blockedBanner'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Text(l10n.chatBlockedBanner),
                ),
              Expanded(child: _messageList(state)),
              if (state.error case final error?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    key: const Key('chat.error'),
                    error == AppErrorCode.blocked
                        ? l10n.chatBlocked
                        : error.message(l10n),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              _inputBar(state, l10n),
            ],
          ),
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(_provider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _messageList(ChatRoomState state) {
    final messages = state.messages;
    final timezone = state.conversation.timezone;
    final extra = state.isLoadingMore ? 1 : 0;
    return ListView.builder(
      key: const Key('chat.messages'),
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: messages.length + extra,
      itemBuilder: (context, index) {
        if (index == messages.length) {
          return const Padding(
            padding: EdgeInsets.all(8),
            child: Center(child: ButtonSpinner()),
          );
        }
        // 反向清單：index 0 是最新的一則
        final i = messages.length - 1 - index;
        final message = messages[i];
        final local = inShopTime(message.createdAt, timezone);
        final previous = i > 0
            ? inShopTime(messages[i - 1].createdAt, timezone)
            : null;
        final newDay =
            previous == null || dateOnly(previous) != dateOnly(local);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (newDay) _DateDivider(local),
            if (message.isSystem)
              _SystemCard(
                message: message,
                onViewBooking: message.bookingId == null
                    ? null
                    : () => context.push(
                        state.asMerchant
                            ? Routes.merchantBookingDetail(message.bookingId!)
                            : Routes.bookingDetail(message.bookingId!),
                      ),
              )
            else
              _Bubble(
                message: message,
                mine: message.senderId == state.myUserId,
                time: hm(local),
                onReport: message.senderId == state.myUserId
                    ? null
                    : () => _report(messageId: message.id),
              ),
          ],
        );
      },
    );
  }

  Widget _inputBar(ChatRoomState state, AppLocalizations l10n) {
    final closed = state.conversation.isPartyDeleted;
    final canSend =
        !closed && !state.isSending && _input.text.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('chat.input'),
              controller: _input,
              // 對方已刪除帳號：不能再傳訊息（伺服器也會拒絕）
              enabled: !closed,
              minLines: 1,
              maxLines: 5,
              maxLength: 1000,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: closed
                    ? l10n.chatPartyDeletedHint
                    : l10n.chatInputHint,
                counterText: '',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            key: const Key('chat.send'),
            tooltip: l10n.chatSend,
            onPressed: canSend ? _send : null,
            icon: state.isSending
                ? const ButtonSpinner()
                : const Icon(Icons.send),
          ),
        ],
      ),
    );
  }
}

class _DateDivider extends StatelessWidget {
  const _DateDivider(this.day);

  final DateTime day;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(
      dateWithWeekday(day, AppLocalizations.of(context)),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.labelSmall,
    ),
  );
}

class _SystemCard extends StatelessWidget {
  const _SystemCard({required this.message, this.onViewBooking});

  final ChatMessage message;
  final VoidCallback? onViewBooking;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Card(
          key: Key('chat.system.${message.id}'),
          margin: const EdgeInsets.symmetric(vertical: 6),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              children: [
                Text(message.body, textAlign: TextAlign.center),
                if (onViewBooking != null)
                  TextButton(
                    onPressed: onViewBooking,
                    child: Text(l10n.chatViewBooking),
                  )
                else
                  const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.mine,
    required this.time,
    this.onReport,
  });

  final ChatMessage message;
  final bool mine;
  final String time;

  /// 長按對方的訊息 → 檢舉此訊息
  final VoidCallback? onReport;

  Future<void> _showActions(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final report = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: ListTile(
          key: const Key('chat.reportMessage'),
          leading: const Icon(Icons.flag_outlined),
          title: Text(l10n.chatReportMessage),
          onTap: () => Navigator.of(context).pop(true),
        ),
      ),
    );
    if (report == true) onReport?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bubble = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.7,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: mine
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(message.body),
        ),
      ),
    );
    final timeText = Text(time, style: Theme.of(context).textTheme.labelSmall);
    return GestureDetector(
      onLongPress: onReport == null ? null : () => _showActions(context),
      child: Padding(
        key: Key('chat.message.${message.id}'),
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: mine
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: mine
              ? [timeText, const SizedBox(width: 6), Flexible(child: bubble)]
              : [Flexible(child: bubble), const SizedBox(width: 6), timeText],
        ),
      ),
    );
  }
}
