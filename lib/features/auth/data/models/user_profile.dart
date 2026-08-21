import 'package:freezed_annotation/freezed_annotation.dart';

part 'user_profile.freezed.dart';
part 'user_profile.g.dart';

/// User returned by `GET /auth/me` and (partially) by `POST /auth/login`.
///
/// Fields that only `/auth/me` returns are nullable so the very same model can
/// parse both payloads without a second class.
@freezed
abstract class UserProfile with _$UserProfile {
  const factory UserProfile({
    required int id,
    required String username,
    required String email,
    required String firstName,
    required String lastName,
    String? image,
    String? gender,
    String? phone,
  }) = _UserProfile;

  const UserProfile._();

  factory UserProfile.fromJson(Map<String, dynamic> json) =>
      _$UserProfileFromJson(json);

  String get fullName => '$firstName $lastName'.trim();

  String get initials {
    final first = firstName.isNotEmpty ? firstName[0] : '';
    final last = lastName.isNotEmpty ? lastName[0] : '';
    final value = '$first$last'.trim();
    return value.isEmpty ? '?' : value.toUpperCase();
  }
}
