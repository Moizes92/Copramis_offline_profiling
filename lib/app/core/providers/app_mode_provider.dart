import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppMode {
  growerPremise,
  stockTraceability;

  String get title => switch (this) {
    AppMode.growerPremise => 'Grower / Premise',
    AppMode.stockTraceability => 'Stock Traceability',
  };

  String get storageValue => switch (this) {
    AppMode.growerPremise => 'grower_premise',
    AppMode.stockTraceability => 'stock_traceability',
  };

  static AppMode fromStorage(String? value) {
    return switch (value) {
      'stock_traceability' => AppMode.stockTraceability,
      _ => AppMode.growerPremise,
    };
  }
}

class AppModeNotifier extends AsyncNotifier<AppMode> {
  static const _key = 'selected_app_mode';

  @override
  Future<AppMode> build() async {
    final prefs = await SharedPreferences.getInstance();
    return AppMode.fromStorage(prefs.getString(_key));
  }

  Future<bool> hasSavedMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_key);
  }

  Future<void> setMode(AppMode mode) async {
    state = AsyncData(mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.storageValue);
  }

  Future<void> clearMode() async {
    state = const AsyncData(AppMode.growerPremise);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

final appModeProvider = AsyncNotifierProvider<AppModeNotifier, AppMode>(
  AppModeNotifier.new,
);
