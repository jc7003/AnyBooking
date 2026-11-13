import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../core/format/date_text.dart';
import '../../../../core/time/clock.dart';
import '../../../../core/time/shop_time.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../booking/ui/booking_tile.dart';
import '../../../shop/domain/business_hours.dart';
import '../../domain/time_off.dart';
import '../../domain/time_off_range.dart';
import 'new_time_off_view_model.dart';

/// M10 新增請假（/merchant/time-off/new，docs/08 §2、docs/09 §3.8）
class NewTimeOffView extends ConsumerStatefulWidget {
  const NewTimeOffView({super.key});

  @override
  ConsumerState<NewTimeOffView> createState() => _NewTimeOffViewState();
}

class _NewTimeOffViewState extends ConsumerState<NewTimeOffView> {
  final _reason = TextEditingController();
  late final TextEditingController _message;
  var _invalidRange = false;

  NewTimeOffViewModel get _viewModel =>
      ref.read(newTimeOffViewModelProvider.notifier);

  @override
  void initState() {
    super.initState();
    _message = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_message.text.isEmpty) {
      _message.text = AppLocalizations.of(context).timeOffDefaultMessage;
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    _message.dispose();
    super.dispose();
  }

  void _close(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    context.pop();
  }

  Future<void> _next(NewTimeOffState state) async {
    final l10n = AppLocalizations.of(context);
    final result = await _viewModel.next();
    if (!mounted) return;
    setState(() => _invalidRange = result == TimeOffNext.invalidRange);
    if (result != TimeOffNext.noneAffected) return;

    final latest = ref.read(newTimeOffViewModelProvider).value!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.timeOffConfirmTitle),
        content: Text(
          l10n.timeOffConfirmMessage(
            timeOffRangeText(latest.start!, latest.end!, latest.timezone, l10n),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('timeOff.confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.timeOffTitle),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (await _viewModel.create(reason: _reason.text) && mounted) {
      final step = ref.read(newTimeOffViewModelProvider).value?.step;
      // 預覽之後才有新預約時，會一併取消並顯示完成畫面
      if (step != TimeOffStep.done) _close(l10n.timeOffCreated);
    }
  }

  Future<void> _createWithCancellations() async {
    final l10n = AppLocalizations.of(context);
    final ok = await _viewModel.create(
      reason: _reason.text,
      message: _message.text,
    );
    if (!ok || !mounted) return;
    final step = ref.read(newTimeOffViewModelProvider).value?.step;
    // 預覽之後預約都已經被取消（例如客人自己取消）：直接回到列表
    if (step != TimeOffStep.done) _close(l10n.timeOffCreated);
  }

  Future<void> _openChat(String customerId) async {
    final id = await _viewModel.conversationWith(customerId);
    if (id != null && mounted) await context.push(Routes.chat(id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(newTimeOffViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          async.value?.step == TimeOffStep.done
              ? l10n.timeOffDoneTitle
              : l10n.timeOffAdd,
        ),
        automaticallyImplyLeading: async.value?.step != TimeOffStep.done,
      ),
      body: switch (async) {
        AsyncValue(value: final state?) => SafeArea(
          child: switch (state.step) {
            TimeOffStep.form => _form(state, l10n),
            TimeOffStep.review => _review(state, l10n),
            TimeOffStep.done => _done(state, l10n),
          },
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(newTimeOffViewModelProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget? _errorText(NewTimeOffState state, AppLocalizations l10n) {
    final text = _invalidRange && state.step == TimeOffStep.form
        ? l10n.timeOffInvalidRange
        : switch (state.error) {
            null => null,
            AppErrorCode.reasonRequired => l10n.timeOffMessageRequired,
            final code => code.message(l10n),
          };
    if (text == null) return null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        key: const Key('timeOff.error'),
        text,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }

  Future<DateTime?> _pickDate(DateTime initial, String timezone) {
    final today = shopToday(ref.read(clockProvider)(), timezone);
    return showDatePicker(
      context: context,
      initialDate: initial.isBefore(today) ? today : initial,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
  }

  Widget _form(NewTimeOffState state, AppLocalizations l10n) {
    final draft = state.draft;
    void update(TimeOffDraft next) {
      setState(() => _invalidRange = false);
      _viewModel.updateDraft(next);
    }

    Widget dateTile(
      Key key,
      String label,
      DateTime date,
      ValueChanged<DateTime> onPicked,
    ) => ListTile(
      key: key,
      title: Text(label),
      trailing: Text(dateWithWeekday(date, l10n)),
      onTap: () async {
        final picked = await _pickDate(date, state.timezone);
        if (picked != null) onPicked(picked);
      },
    );

    Widget timeDropdown(Key key, int value, ValueChanged<int> onChanged) =>
        DropdownButton<int>(
          key: key,
          value: value,
          menuMaxHeight: 320,
          items: [
            for (final m in timeOptions)
              DropdownMenuItem(value: m, child: Text(formatMinutes(m))),
          ],
          onChanged: (m) => m == null ? null : onChanged(m),
        );

    return ListView(
      children: [
        SwitchListTile(
          key: const Key('timeOff.allDay'),
          title: Text(l10n.timeOffAllDay),
          value: draft.allDay,
          onChanged: (v) => update(draft.copyWith(allDay: v)),
        ),
        if (draft.allDay) ...[
          dateTile(
            const Key('timeOff.startDate'),
            l10n.timeOffStartDate,
            draft.startDate,
            (d) => update(draft.copyWith(startDate: d)),
          ),
          dateTile(
            const Key('timeOff.endDate'),
            l10n.timeOffEndDate,
            draft.endDate,
            (d) => update(draft.copyWith(endDate: d)),
          ),
        ] else ...[
          dateTile(
            const Key('timeOff.date'),
            l10n.timeOffDate,
            draft.startDate,
            (d) => update(draft.copyWith(startDate: d, endDate: d)),
          ),
          ListTile(
            title: Text(l10n.timeOffStartTime),
            trailing: timeDropdown(
              const Key('timeOff.startTime'),
              draft.startMinutes,
              (m) => update(draft.copyWith(startMinutes: m)),
            ),
          ),
          ListTile(
            title: Text(l10n.timeOffEndTime),
            trailing: timeDropdown(
              const Key('timeOff.endTime'),
              draft.endMinutes,
              (m) => update(draft.copyWith(endMinutes: m)),
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            key: const Key('timeOff.reason'),
            controller: _reason,
            maxLength: 200,
            decoration: InputDecoration(
              labelText: l10n.timeOffReasonLabel,
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        ?_errorText(state, l10n),
        Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            key: const Key('timeOff.next'),
            onPressed: state.isBusy ? null : () => _next(state),
            child: state.isBusy
                ? const ButtonSpinner()
                : Text(l10n.timeOffNext),
          ),
        ),
      ],
    );
  }

  Widget _review(NewTimeOffState state, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ListView(
      children: [
        ListTile(
          title: Text(
            l10n.timeOffAffectedTitle(state.affected.length),
            style: theme.textTheme.titleMedium,
          ),
          subtitle: Text(
            timeOffRangeText(state.start!, state.end!, state.timezone, l10n),
          ),
        ),
        for (final b in state.affected)
          _AffectedTile(booking: b, timezone: state.timezone),
        const Divider(),
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            key: const Key('timeOff.message'),
            controller: _message,
            maxLength: 1000,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: l10n.timeOffMessageLabel,
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        ?_errorText(state, l10n),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: FilledButton(
            key: const Key('timeOff.cancelAndCreate'),
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            onPressed: state.isBusy ? null : _createWithCancellations,
            child: state.isBusy
                ? const ButtonSpinner()
                : Text(l10n.timeOffCancelAndCreate),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: TextButton(
            onPressed: state.isBusy ? null : _viewModel.backToForm,
            child: Text(l10n.timeOffBack),
          ),
        ),
      ],
    );
  }

  Widget _done(NewTimeOffState state, AppLocalizations l10n) {
    final theme = Theme.of(context);
    // 同一位客人可能有多筆預約，只列一次
    final customers = <String, AffectedBooking>{
      for (final b in state.cancelled) b.customerId: b,
    }.values.toList();
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        Icon(
          Icons.check_circle_outline,
          size: 56,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: 12),
        Text(
          l10n.timeOffNotified(customers.length),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        ?_errorText(state, l10n),
        for (final b in customers)
          ListTile(
            key: Key('timeOff.done.${b.customerId}'),
            leading: const Icon(Icons.person_outline),
            title: Text(
              b.customerName.isEmpty ? l10n.customerUnknown : b.customerName,
            ),
            trailing: OutlinedButton(
              onPressed: () => _openChat(b.customerId),
              child: Text(l10n.chatSendMessage),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            key: const Key('timeOff.done'),
            onPressed: () => context.pop(),
            child: Text(l10n.timeOffDone),
          ),
        ),
      ],
    );
  }
}

class _AffectedTile extends StatelessWidget {
  const _AffectedTile({required this.booking, required this.timezone});

  final AffectedBooking booking;
  final String timezone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      key: Key('timeOff.affected.${booking.id}'),
      title: Text(
        booking.customerName.isEmpty
            ? l10n.customerUnknown
            : booking.customerName,
      ),
      subtitle: Text(
        '${dateTimeText(inShopTime(booking.startsAt, timezone), l10n)} · '
        '${booking.serviceName}',
      ),
      trailing: BookingStatusChip(status: booking.status),
    );
  }
}
