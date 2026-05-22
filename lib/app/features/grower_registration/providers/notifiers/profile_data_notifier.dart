import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:copramis_tool/app/features/grower_registration/models/profile_data.dart';

part 'profile_data_notifier.g.dart';

/// Profile data provider
@Riverpod(keepAlive: true)
class ProfileDataNotifier extends _$ProfileDataNotifier {
  @override
  ProfileData build() => const ProfileData();

  void updateFirstName(String value) =>
      state = state.copyWith(firstName: value);

  void updateLastName(String value) => state = state.copyWith(lastName: value);

  void updatePhoneNumber(String value) =>
      state = state.copyWith(phoneNumber: value);

  void updateIdNumber(String value) => state = state.copyWith(idNumber: value);

  void updateEmail(String value) => state = state.copyWith(email: value);

  void updateAddress(String value) => state = state.copyWith(address: value);

  void updateBusinessName(String value) =>
      state = state.copyWith(businessName: value);

  void updateTinNumber(String value) =>
      state = state.copyWith(tinNumber: value);

  void updateVillageId(String? value) =>
      state = state.copyWith(villageId: value);

  void updateWardId(String? value) {
    if (value == null) {
      state = state.copyWith(clearWardId: true, clearVillageId: true);
    } else {
      state = state.copyWith(wardId: value);
    }
  }

  void updateApplicantType(String? value) {
    if (value == null) {
      state = state.copyWith(clearApplicantType: true);
    } else {
      state = state.copyWith(applicantType: value);
    }
  }

  void reset() => state = const ProfileData();
}
