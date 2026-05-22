import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../views/widgets/saved_farm_model.dart';

/// Notifier for managing saved farms list across step navigation.
/// keepAlive so farms survive when moving between registration steps.
class SavedFarmsNotifier extends Notifier<List<SavedFarm>> {
  @override
  List<SavedFarm> build() => [];

  /// Add a new farm to the list
  void addFarm(SavedFarm farm) {
    state = [...state, farm];
    debugPrint('[Farms] ➕ Farm added (total: ${state.length})');
  }

  /// Update an existing farm at the given index
  void updateFarm(int index, SavedFarm farm) {
    if (index < 0 || index >= state.length) return;
    final updated = [...state];
    updated[index] = farm;
    state = updated;
    debugPrint('[Farms] ✏️ Farm $index updated');
  }

  /// Delete a farm at the given index
  void deleteFarm(int index) {
    if (index < 0 || index >= state.length) return;
    final updated = [...state]..removeAt(index);
    state = updated;
    debugPrint('[Farms] 🗑️ Farm $index deleted (total: ${state.length})');
  }

  /// Clear all saved farms
  void reset() {
    state = [];
    debugPrint('[Farms] 🔄 All farms cleared');
  }
}

/// Provider for saved farms - keepAlive so it persists across step navigation
final savedFarmsProvider =
    NotifierProvider<SavedFarmsNotifier, List<SavedFarm>>(() {
      return SavedFarmsNotifier();
    });
