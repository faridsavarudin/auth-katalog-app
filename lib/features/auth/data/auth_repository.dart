import 'package:dio/dio.dart';

import '../../../core/auth/auth_tokens.dart';
import '../../../core/auth/token_storage.dart';
import '../../../core/config/app_config.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/error/failure_mapper.dart';
import 'models/user_profile.dart';

/// Owns every auth HTTP call and the persistence of the resulting tokens.
///
/// Two Dio instances are injected on purpose:
///  * [_publicClient] has no auth interceptor — used for `/auth/login`, which
///    must never carry (or try to refresh) a token;
///  * [_authenticatedClient] carries the interceptor — used for `/auth/me`,
///    the protected call that triggers the refresh flow.
class AuthRepository {
  AuthRepository({
    required Dio publicClient,
    required Dio authenticatedClient,
    required TokenStorage storage,
  }) : _publicClient = publicClient,
       _authenticatedClient = authenticatedClient,
       _storage = storage;

  final Dio _publicClient;
  final Dio _authenticatedClient;
  final TokenStorage _storage;

  /// Logs in and persists the token pair in secure storage.
  ///
  /// The login response also contains the user, so the caller gets a profile
  /// without a second round trip.
  Future<UserProfile> login({
    required String username,
    required String password,
  }) {
    return guardFailure(() async {
      final response = await _publicClient.post<Map<String, dynamic>>(
        '/auth/login',
        data: <String, dynamic>{
          'username': username,
          'password': password,
          'expiresInMins': AppConfig.tokenExpiresInMinutes,
        },
      );

      final data = response.data;
      if (data == null) {
        throw const UnknownFailure('Respons login kosong.');
      }

      await _storage.write(AuthTokens.fromJson(data));
      return UserProfile.fromJson(data);
    });
  }

  /// Protected call. A `401` here is what makes the interceptor refresh.
  Future<UserProfile> fetchProfile() {
    return guardFailure(() async {
      final response = await _authenticatedClient.get<Map<String, dynamic>>(
        '/auth/me',
      );

      final data = response.data;
      if (data == null) {
        throw const UnknownFailure('Respons profil kosong.');
      }
      return UserProfile.fromJson(data);
    });
  }

  /// dummyjson has no logout endpoint: dropping the tokens *is* the logout.
  Future<void> logout() => _storage.clear();

  Future<bool> hasSession() async => await _storage.read() != null;
}
