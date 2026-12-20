import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../repositories/coupon_repository.dart';
import 'app_providers.dart';

final couponRepositoryProvider = Provider<CouponRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return CouponRepository(client);
});

final couponAdminStatusProvider = FutureProvider<bool>((ref) async {
  final auth = ref.watch(authStateProvider);
  if (AppConfig.isDemo || !auth.isAuthenticated) return false;
  final repository = ref.watch(couponRepositoryProvider);
  if (repository == null) return false;
  return repository.isAdmin();
});
