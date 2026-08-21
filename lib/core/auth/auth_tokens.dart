import 'package:freezed_annotation/freezed_annotation.dart';

part 'auth_tokens.freezed.dart';
part 'auth_tokens.g.dart';

/// The pair of JWTs returned by `POST /auth/login` and `POST /auth/refresh`.
///
/// Both endpoints answer with the same two fields, so a single model covers
/// them; the login response simply carries extra user fields we ignore here
/// (they are parsed into `UserProfile` instead).
@freezed
abstract class AuthTokens with _$AuthTokens {
  const factory AuthTokens({
    required String accessToken,
    required String refreshToken,
  }) = _AuthTokens;

  factory AuthTokens.fromJson(Map<String, dynamic> json) =>
      _$AuthTokensFromJson(json);
}
