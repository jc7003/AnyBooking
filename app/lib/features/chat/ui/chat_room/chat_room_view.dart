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
      appBar: AppBar(title: Text(title)),
      body: switch (async) {
        AsyncValue(value: final state?) => SafeArea(
          child: Column(
            children: [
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
              ),
          ],
        );
      },
    );
  }

  Widget _inputBar(ChatRoomState state, AppLocalizations l10n) {
    final canSend = !state.isSending && _input.text.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('chat.input'),
              controller: _input,
              minLines: 1,
              maxLines: 5,
              maxLength: 1000,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: l10n.chatInputHint,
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
  });

  final ChatMessage message;
  final bool mine;
  final String time;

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
          child: SelectableText(message.body),
        ),
      ),
    );
    final timeText = Text(time, style: Theme.of(context).textTheme.labelSmall);
    return Padding(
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
    );
  }
}
