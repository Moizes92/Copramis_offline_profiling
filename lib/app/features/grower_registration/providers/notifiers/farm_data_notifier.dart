import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:copramis_tool/app/features/grower_registration/models/lat_lng.dart';
import 'package:copramis_tool/app/features/grower_registration/models/farm_data.dart';

part 'farm_data_notifier.g.dart';

/// Farm data provider
@Riverpod(keepAlive: true)
class FarmDataNotifier extends _$FarmDataNotifier {
  @override
  FarmData build() => const FarmData();

  void updateFarmSize(double value) => state = state.copyWith(farmSize: value);

  void updateSizeUnit(String value) => state = state.copyWith(sizeUnit: value);

  void updateCoconutTrees(int value) =>
      state = state.copyWith(coconutTrees: value);

  void updateFarmLocation(String value) =>
      state = state.copyWith(farmLocation: value);

  void updateBoundaryPoints(List<LatLng> points) =>
      state = state.copyWith(boundaryPoints: points);

  void addBoundaryPoint(LatLng point) {
    final newPoints = List<LatLng>.from(state.boundaryPoints)..add(point);
    state = state.copyWith(boundaryPoints: newPoints);
  }

  void removeBoundaryPoint(int index) {
    final newPoints = List<LatLng>.from(state.boundaryPoints)..removeAt(index);
    state = state.copyWith(boundaryPoints: newPoints);
  }

  void clearBoundaryPoints() => state = state.copyWith(boundaryPoints: []);

  void reset() => state = const FarmData();
}
