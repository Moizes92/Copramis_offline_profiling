import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/stock_schedule_models.dart';
import '../repositories/stock_schedule_repository.dart';

final stockScheduleRepositoryProvider = Provider<StockScheduleRepository>(
  (ref) => StockScheduleRepository(),
);

final stockScheduleProvider =
    NotifierProvider<StockScheduleNotifier, List<StockScheduleEntry>>(
      StockScheduleNotifier.new,
    );

final nextStockScheduleProvider = Provider<StockScheduleEntry?>((ref) {
  final schedules = ref.watch(stockScheduleProvider);
  final now = DateTime.now();
  final candidates =
      schedules.where((item) => !isPastSchedule(item, now)).toList()
        ..sort((a, b) => a.plannedDate.compareTo(b.plannedDate));
  return candidates.isEmpty ? null : candidates.first;
});

class StockScheduleNotifier extends Notifier<List<StockScheduleEntry>> {
  static const _uuid = Uuid();

  @override
  List<StockScheduleEntry> build() {
    Future.microtask(load);
    return const [];
  }

  Future<void> load() async {
    state = await ref.read(stockScheduleRepositoryProvider).getSchedules();
  }

  Future<void> submitSchedules(List<StockScheduleEntry> entries) async {
    final repository = ref.read(stockScheduleRepositoryProvider);
    final created = <StockScheduleEntry>[];
    for (final entry in entries) {
      created.add(await repository.create(entry));
    }
    state = [...state, ...created]
      ..sort((a, b) => a.plannedDate.compareTo(b.plannedDate));
  }

  StockScheduleEntry createDraft({
    required DateTime plannedDate,
    required String location,
    required int plannedGrowers,
    String? locationId,
    String? regionId,
    String? districtId,
    String? councilId,
    String? wardId,
    String? villageId,
  }) => StockScheduleEntry(
    id: _uuid.v4(),
    plannedDate: stockScheduleDateOnly(plannedDate),
    location: location.trim(),
    plannedGrowers: plannedGrowers,
    locationId: locationId,
    regionId: regionId,
    districtId: districtId,
    councilId: councilId,
    wardId: wardId,
    villageId: villageId,
  );
}
