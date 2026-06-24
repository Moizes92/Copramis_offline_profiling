import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/stock_schedule_models.dart';

final stockScheduleProvider =
    NotifierProvider<StockScheduleNotifier, List<StockScheduleEntry>>(
      StockScheduleNotifier.new,
    );

final nextStockScheduleProvider = Provider<StockScheduleEntry?>((ref) {
  final schedules = ref.watch(stockScheduleProvider);
  final now = DateTime.now();
  final todaySchedules =
      schedules.where((item) => isTodaySchedule(item, now)).toList()
        ..sort((a, b) => a.plannedDate.compareTo(b.plannedDate));
  if (todaySchedules.isNotEmpty) return todaySchedules.first;

  final upcomingSchedules =
      schedules.where((item) => !isPastSchedule(item, now)).toList()
        ..sort((a, b) => a.plannedDate.compareTo(b.plannedDate));
  if (upcomingSchedules.isNotEmpty) return upcomingSchedules.first;
  return null;
});

class StockScheduleNotifier extends Notifier<List<StockScheduleEntry>> {
  static const _uuid = Uuid();

  @override
  List<StockScheduleEntry> build() => const [];

  void submitSchedules(List<StockScheduleEntry> entries) {
    final submittedAt = DateTime.now();
    final submitted = entries
        .map((entry) => entry.copyWith(submittedAt: submittedAt))
        .toList();
    state = [...state, ...submitted]
      ..sort((a, b) => a.plannedDate.compareTo(b.plannedDate));
  }

  StockScheduleEntry createDraft({
    required DateTime plannedDate,
    required String location,
    required int plannedGrowers,
  }) {
    return StockScheduleEntry(
      id: _uuid.v4(),
      plannedDate: stockScheduleDateOnly(plannedDate),
      location: location.trim(),
      plannedGrowers: plannedGrowers,
    );
  }

  void markCheckedIn(String id) {
    state = state
        .map(
          (entry) => entry.id == id
              ? entry.copyWith(checkedInAt: DateTime.now())
              : entry,
        )
        .toList();
  }
}
