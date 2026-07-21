class StockScheduleEntry {
  const StockScheduleEntry({
    required this.id,
    required this.plannedDate,
    required this.location,
    required this.plannedGrowers,
    this.submittedAt,
    this.checkedInAt,
    this.locationId,
    this.regionId,
    this.districtId,
    this.councilId,
    this.wardId,
    this.villageId,
  });

  final String id;
  final DateTime plannedDate;
  final String location;
  final int plannedGrowers;
  final DateTime? submittedAt;
  final DateTime? checkedInAt;
  final String? locationId;
  final String? regionId;
  final String? districtId;
  final String? councilId;
  final String? wardId;
  final String? villageId;

  factory StockScheduleEntry.fromJson(Map<String, dynamic> json) {
    return StockScheduleEntry(
      id: json['id']?.toString() ?? '',
      plannedDate:
          DateTime.tryParse(json['plannedDate']?.toString() ?? '') ??
          DateTime.now(),
      location:
          json['locationName']?.toString() ??
          json['location']?.toString() ??
          '',
      plannedGrowers:
          (json['growersToVisitCount'] as num?)?.toInt() ??
          (json['farmsToVisitCount'] as num?)?.toInt() ??
          1,
      locationId: json['locationId']?.toString(),
      regionId: json['regionId']?.toString(),
      districtId: json['districtId']?.toString(),
      councilId: json['councilId']?.toString(),
      wardId: json['wardId']?.toString(),
      villageId: json['villageId']?.toString(),
    );
  }

  Map<String, dynamic> toPayload() => {
    'plannedDate':
        '${plannedDate.year}-${plannedDate.month.toString().padLeft(2, '0')}-${plannedDate.day.toString().padLeft(2, '0')}',
    'locationId': locationId,
    'locationName': location,
    'regionId': regionId,
    'districtId': districtId,
    'councilId': councilId,
    'wardId': wardId,
    'villageId': villageId,
    'growersToVisitCount': plannedGrowers,
  }..removeWhere((key, value) => value == null || value == '');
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

class StockScheduleLocation {
  const StockScheduleLocation({required this.id, required this.name});
  final String id;
  final String name;
  factory StockScheduleLocation.fromJson(Map<String, dynamic> json) =>
      StockScheduleLocation(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
      );
}
