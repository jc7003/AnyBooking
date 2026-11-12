/// 某天能否預約（docs/05 §1）
enum DayStatus {
  open('open'),
  full('full'),
  cutoff('cutoff'),
  closed('closed'),
  outOfWindow('out_of_window'),
  limitReached('limit_reached'),
  blocked('blocked');

  const DayStatus(this.value);

  final String value;

  static DayStatus parse(String value) =>
      values.firstWhere((s) => s.value == value, orElse: () => closed);

  /// 月曆上可以點選、會有時段可看的日子
  bool get hasSlots => this == open || this == limitReached;
}

/// 一個可預約的時段 [startsAt, endsAt)，時間為 UTC
class TimeSlot {
  const TimeSlot({required this.startsAt, required this.endsAt});

  factory TimeSlot.fromJson(Map<String, dynamic> json) => TimeSlot(
    startsAt: DateTime.parse(json['starts_at'] as String),
    endsAt: DateTime.parse(json['ends_at'] as String),
  );

  final DateTime startsAt;
  final DateTime endsAt;

  @override
  bool operator ==(Object other) =>
      other is TimeSlot && other.startsAt == startsAt && other.endsAt == endsAt;

  @override
  int get hashCode => Object.hash(startsAt, endsAt);
}

/// get_available_slots 的結果
class DaySlots {
  const DaySlots({
    required this.date,
    required this.status,
    required this.slots,
  });

  /// 店家時區的日期（只有年月日）
  final DateTime date;
  final DayStatus status;
  final List<TimeSlot> slots;
}

/// 時段分組：上午（< 12:00）、下午（12:00–18:00）、晚上（≥ 18:00），docs/09 §2.1
enum SlotPeriod { morning, afternoon, evening }

/// 依店家時區的開始時間分組，各組保持原本的順序；沒有時段的組不列出
Map<SlotPeriod, List<TimeSlot>> groupSlots(
  List<TimeSlot> slots,
  DateTime Function(DateTime) toShopTime,
) {
  final groups = <SlotPeriod, List<TimeSlot>>{};
  for (final slot in slots) {
    final hour = toShopTime(slot.startsAt).hour;
    final period = hour < 12
        ? SlotPeriod.morning
        : hour < 18
        ? SlotPeriod.afternoon
        : SlotPeriod.evening;
    (groups[period] ??= []).add(slot);
  }
  return {for (final p in SlotPeriod.values) p: ?groups[p]};
}
