import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../di/providers.dart';
import '../data/models/user_profile.dart';

/// `GET /auth/me`: the protected call that exercises the refresh interceptor.
///
/// Auto-disposed so a new login never shows the previous user's profile.
final profileProvider = FutureProvider.autoDispose<UserProfile>((ref) {
  return ref.watch(authRepositoryProvider).fetchProfile();
});
