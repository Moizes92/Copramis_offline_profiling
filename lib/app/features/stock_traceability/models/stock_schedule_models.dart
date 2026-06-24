class StockScheduleEntry {
  const StockScheduleEntry({
    required this.id,
    required this.plannedDate,
    required this.location,
    required this.plannedGrowers,
    this.submittedAt,
    this.checkedInAt,
  });

  final String id;
  final DateTime plannedDate;
  final String location;
  final int plannedGrowers;
  final DateTime? submittedAt;
  final DateTime? checkedInAt;

  bool get isSubmitted => submittedAt != null;
  bool get isCheckedIn => checkedInAt != null;

  StockScheduleEntry copyWith({
    String? id,
    DateTime? plannedDate,
    String? location,
    int? plannedGrowers,
    DateTime? submittedAt,
    DateTime? checkedInAt,
  }) {
    return StockScheduleEntry(
      id: id ?? this.id,
      plannedDate: plannedDate ?? this.plannedDate,
      location: location ?? this.location,
      plannedGrowers: plannedGrowers ?? this.plannedGrowers,
      submittedAt: submittedAt ?? this.submittedAt,
      checkedInAt: checkedInAt ?? this.checkedInAt,
    );
  }
}

enum StockScheduleFilter { today, upcoming, past }

String stockScheduleStatusLabel(StockScheduleEntry entry, DateTime now) {
  if (entry.isCheckedIn) return 'Checked in';
  if (_isSameDay(entry.plannedDate, now)) return 'Today';
  if (entry.plannedDate.isBefore(_dateOnly(now))) return 'Past';
  return 'Upcoming';
}

bool isTodaySchedule(StockScheduleEntry entry, DateTime now) {
  return _isSameDay(entry.plannedDate, now);
}

bool isUpcomingSchedule(StockScheduleEntry entry, DateTime now) {
  final today = _dateOnly(now);
  return _dateOnly(entry.plannedDate).isAfter(today);
}

bool isPastSchedule(StockScheduleEntry entry, DateTime now) {
  final today = _dateOnly(now);
  return _dateOnly(entry.plannedDate).isBefore(today);
}

DateTime stockScheduleDateOnly(DateTime value) => _dateOnly(value);

bool _isSameDay(DateTime left, DateTime right) {
  return left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
}

DateTime _dateOnly(DateTime value) {
  return DateTime(value.year, value.month, value.day);
}
