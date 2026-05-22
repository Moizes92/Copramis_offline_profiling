import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:copramis_tool/app/features/grower_registration/models/details_data.dart';

part 'details_data_notifier.g.dart';

/// Details data provider
@Riverpod(keepAlive: true)
class DetailsDataNotifier extends _$DetailsDataNotifier {
  @override
  DetailsData build() => const DetailsData();

  void updateNotes(String value) => state = state.copyWith(notes: value);

  void updateAgreedToTerms(bool value) =>
      state = state.copyWith(agreedToTerms: value);

  void reset() => state = const DetailsData();
}
