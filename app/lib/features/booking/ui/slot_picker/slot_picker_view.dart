import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../../app/routes.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../core/format/date_text.dart';
import '../../../../core/format/duration_text.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/booking_draft.dart';
import '../../domain/slots.dart';
import 'slot_picker_view_model.dart';

/// C04 選擇時段（/shops/:shopId/book?service=）
class SlotPickerView extends ConsumerStatefulWidget {
  const SlotPickerView({
    super.key,
    required this.shopId,
    required this.serviceId,
  });

  final String shopId;
  final String serviceId;

  @override
  ConsumerState<SlotPickerView> createState() => _SlotPickerViewState();
}

class _SlotPickerViewState extends ConsumerState<SlotPickerView> {
  late final AppLifecycleListener _lifecycle;

  SlotPickerViewModelProvider get _provider =>
      slotPickerViewModelProvider(widget.shopId, widget.serviceId);
  SlotPickerViewModel get _viewModel => ref.read(_provider.notifier);

  @override
  void initState() {
    super.initState();
    // 回到前景時重新查詢（docs/09 §2.1）
    _lifecycle = AppLifecycleListener(onResume: () => _viewModel.refresh());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _openConfirm(SlotPickerState state, TimeSlot slot) async {
    final failed = await context.push<bool>(
      Routes.bookConfirm(widget.shopId),
      extra: BookingDraft(shop: state.shop, service: state.service, slot: slot),
    );
    // C05 送出失敗會帶 true 回來：重新整理時段（docs/09 §2.2）
    if (failed == true) await _viewModel.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(_provider);

    return Scaffold(
      appBar: AppBar(
        title: Text(switch (async.value?.service) {
          final service? => [
            l10n.slotServiceTitle(
              service.name,
              durationText(service.durationMinutes, l10n),
            ),
            if (service.price case final price?) l10n.priceTwd(price),
          ].join(' · '),
          null => '',
        }),
      ),
      body: switch (async) {
        AsyncData(:final value) => SafeArea(
          child: ListView(
            children: [
              if (value.isLoadingMonth || value.isLoadingSlots)
                const LinearProgressIndicator()
              else
                const SizedBox(height: 4),
              if (value.error case final error?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    error.message(l10n),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (value.isBlocked)
                _Message(l10n.dayBlocked)
              else ...[
                _Calendar(
                  state: value,
                  onDaySelected: _viewModel.selectDate,
                  onMonthChanged: _viewModel.changeMonth,
                ),
                const Divider(),
                _DaySection(
                  state: value,
                  onSlotTap: (slot) => _openConfirm(value, slot),
                ),
              ],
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
}

class _Calendar extends StatelessWidget {
  const _Calendar({
    required this.state,
    required this.onDaySelected,
    required this.onMonthChanged,
  });

  final SlotPickerState state;
  final ValueChanged<DateTime> onDaySelected;
  final ValueChanged<DateTime> onMonthChanged;

  /// table_calendar 傳入的日期是 UTC，轉回本地的年月日來查狀態
  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selected = state.selectedDate;
    final focused =
        selected != null &&
            selected.year == state.focusedMonth.year &&
            selected.month == state.focusedMonth.month
        ? selected
        : state.focusedMonth;

    return TableCalendar<void>(
      // intl 的日期格式用 zh_TW（App 介面固定為繁體中文）
      locale: 'zh_TW',
      firstDay: state.firstDay,
      lastDay: state.lastDay,
      focusedDay: focused,
      currentDay: state.today,
      startingDayOfWeek: StartingDayOfWeek.monday,
      availableCalendarFormats: const {CalendarFormat.month: ''},
      headerStyle: const HeaderStyle(
        formatButtonVisible: false,
        titleCentered: true,
      ),
      selectedDayPredicate: (d) => selected != null && isSameDay(d, selected),
      // 已過的日子、超出範圍、還沒讀到狀態的日子不能點
      enabledDayPredicate: (d) {
        final status = state.statusOf(_day(d));
        return status != null && status != DayStatus.outOfWindow;
      },
      onDaySelected: (day, _) => onDaySelected(_day(day)),
      onPageChanged: (day) => onMonthChanged(DateTime(day.year, day.month)),
      calendarBuilders: CalendarBuilders(
        // ● 可預約、× 公休／額滿（docs/09 §2.1）
        markerBuilder: (context, day, _) => switch (state.statusOf(_day(day))) {
          DayStatus.open || DayStatus.limitReached => Positioned(
            bottom: 4,
            child: Icon(Icons.circle, size: 6, color: colors.primary),
          ),
          DayStatus.closed || DayStatus.full => Positioned(
            bottom: 2,
            child: Icon(Icons.close, size: 10, color: colors.outline),
          ),
          _ => null,
        },
      ),
    );
  }
}

class _DaySection extends StatelessWidget {
  const _DaySection({required this.state, required this.onSlotTap});

  final SlotPickerState state;
  final ValueChanged<TimeSlot> onSlotTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final date = state.selectedDate;
    if (date == null) return _Message(l10n.slotPickDate);

    final daySlots = state.daySlots;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(dateWithWeekday(date, l10n), style: theme.textTheme.titleMedium),
          if (daySlots != null) ...[
            if (_statusMessage(daySlots.status, l10n) case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(message),
              ),
            for (final MapEntry(key: period, value: slots) in groupSlots(
              daySlots.slots,
              state.toShopTime,
            ).entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 8),
                child: Text(
                  _periodLabel(period, l10n),
                  style: theme.textTheme.labelLarge,
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final slot in slots)
                    _SlotButton(
                      label: hm(state.toShopTime(slot.startsAt)),
                      // 已達每日上限：時段變灰，點擊時提示（docs/09 §2.1）
                      dimmed: daySlots.status == DayStatus.limitReached,
                      onTap: daySlots.status == DayStatus.limitReached
                          ? () => ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(content: Text(l10n.dayLimitReached)),
                              )
                          : () => onSlotTap(slot),
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  static String? _statusMessage(DayStatus status, AppLocalizations l10n) =>
      switch (status) {
        DayStatus.open => null,
        DayStatus.full => l10n.dayFull,
        DayStatus.cutoff => l10n.dayCutoff,
        DayStatus.closed => l10n.dayClosed,
        DayStatus.outOfWindow => l10n.dayOutOfWindow,
        DayStatus.limitReached => l10n.dayLimitReached,
        DayStatus.blocked => l10n.dayBlocked,
      };

  static String _periodLabel(SlotPeriod period, AppLocalizations l10n) =>
      switch (period) {
        SlotPeriod.morning => l10n.periodMorning,
        SlotPeriod.afternoon => l10n.periodAfternoon,
        SlotPeriod.evening => l10n.periodEvening,
      };
}

class _SlotButton extends StatelessWidget {
  const _SlotButton({
    required this.label,
    required this.dimmed,
    required this.onTap,
  });

  final String label;
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return OutlinedButton(
      key: Key('slot.$label'),
      style: dimmed
          ? OutlinedButton.styleFrom(
              foregroundColor: colors.outline,
              side: BorderSide(color: colors.outlineVariant),
            )
          : null,
      onPressed: onTap,
      child: Text(label),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Center(child: Text(text)),
  );
}
