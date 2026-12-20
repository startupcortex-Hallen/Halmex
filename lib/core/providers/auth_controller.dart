import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../config/app_config.dart';
import '../data/demo_data.dart';
import '../errors/app_exception.dart';
import '../models/app_user.dart';
import '../repositories/coupon_repository.dart';
import 'app_providers.dart';

class AppAuthState {
  const AppAuthState({
    this.user,
    this.loading = false,
    this.error,
    this.couponActivationError,
    this.recoveryMode = false,
    this.confirmationSent = false,
  });

  final AppUser? user;
  final bool loading;
  final String? error;
  final String? couponActivationError;
  final bool recoveryMode;
  final bool confirmationSent;

  bool get isAuthenticated => user != null;

  AppAuthState copyWith({
    AppUser? user,
    bool? loading,
    String? error,
    String? couponActivationError,
    bool? recoveryMode,
    bool? confirmationSent,
    bool clearUser = false,
    bool clearError = false,
    bool clearCouponActivationError = false,
  }) {
    return AppAuthState(
      user: clearUser ? null : (user ?? this.user),
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      couponActivationError: clearCouponActivationError
          ? null
          : (couponActivationError ?? this.couponActivationError),
      recoveryMode: recoveryMode ?? this.recoveryMode,
      confirmationSent: confirmationSent ?? this.confirmationSent,
    );
  }
}

class CouponSignUpResult {
  const CouponSignUpResult({
    this.activated = false,
    this.requiresEmailConfirmation = false,
    this.email,
    this.error,
  });

  final bool activated;
  final bool requiresEmailConfirmation;
  final String? email;
  final String? error;
}

class AuthController extends StateNotifier<AppAuthState> {
  AuthController(this._ref) : super(const AppAuthState(loading: true)) {
    _init();
  }

  final Ref _ref;
  StreamSubscription<sb.AuthState>? _subscription;
  bool _suppressAuthListener = false;
  bool _couponActivationInFlight = false;
  final Set<String> _couponActivatedUsers = <String>{};

  sb.SupabaseClient? get _client => _ref.read(supabaseClientProvider);

  String? _pendingCouponCode(sb.User user) {
    if (_couponActivatedUsers.contains(user.id)) return null;
    final value = user.userMetadata?['coupon_code'];
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<AppAuthState> _stateForAuthUser(
    sb.User user, {
    bool recoveryMode = false,
  }) async {
    final couponError = await _activatePendingCoupon(user);
    final profile = await _profileFromAuth(user);
    return AppAuthState(
      user: profile,
      recoveryMode: recoveryMode,
      couponActivationError: couponError,
    );
  }

  Future<String?> _activatePendingCoupon(
    sb.User user, {
    String? explicitCode,
  }) async {
    final client = _client;
    if (client == null) return null;
    final code = (explicitCode ?? _pendingCouponCode(user))?.trim();
    if (code == null || code.isEmpty) return null;
    if (_couponActivationInFlight || _couponActivatedUsers.contains(user.id)) {
      return null;
    }
    _couponActivationInFlight = true;
    try {
      await CouponRepository(client).redeemCoupon(code: explicitCode);
      _couponActivatedUsers.add(user.id);
      try {
        await client.auth.updateUser(
          sb.UserAttributes(
            data: {'coupon_code': '', 'coupon_activated': true},
          ),
        );
      } catch (_) {
        // Best effort: o resgate já foi registrado e não será duplicado.
      }
      _ref.invalidate(subscriptionProvider);
      _ref.invalidate(storeProvider);
      _ref.invalidate(usageProvider);
      return null;
    } on AppException catch (error) {
      return error.message;
    } catch (error) {
      return friendlyError(error);
    } finally {
      _couponActivationInFlight = false;
    }
  }

  Future<void> _init() async {
    if (AppConfig.isDemo || _client == null) {
      state = const AppAuthState();
      return;
    }

    final current = _client!.auth.currentUser;
    if (current != null) {
      state = await _stateForAuthUser(current);
    } else {
      state = const AppAuthState();
    }

    _subscription = _client!.auth.onAuthStateChange.listen((event) async {
      if (_suppressAuthListener) return;
      final user = event.session?.user;
      if (user == null) {
        state = const AppAuthState();
        return;
      }
      state = await _stateForAuthUser(
        user,
        recoveryMode: event.event == sb.AuthChangeEvent.passwordRecovery,
      );
    });
  }

  Future<AppUser> _profileFromAuth(sb.User user) async {
    final pendingCoupon = _pendingCouponCode(user);
    try {
      final row = await _client!
          .from('profiles')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();
      if (row != null) {
        return AppUser(
          id: user.id,
          email: user.email ?? '',
          name:
              row['name'] as String? ??
              user.userMetadata?['name'] as String? ??
              'Usuário',
          phone: row['phone'] as String?,
          avatarUrl: row['avatar_url'] as String?,
          role: row['role'] as String? ?? 'owner',
          isPlatformAdmin: row['is_platform_admin'] as bool? ?? false,
          pendingCouponCode: pendingCoupon,
        );
      }
    } catch (_) {
      // Profile can be created by the database trigger; fall back to auth metadata.
    }
    return AppUser(
      id: user.id,
      email: user.email ?? '',
      name: user.userMetadata?['name'] as String? ?? 'Usuário',
      role: 'owner',
      pendingCouponCode: pendingCoupon,
    );
  }

  Future<bool> signIn(String email, String password) async {
    state = state.copyWith(
      loading: true,
      clearError: true,
      clearCouponActivationError: true,
      confirmationSent: false,
    );
    try {
      if (AppConfig.isDemo || _client == null) {
        await Future<void>.delayed(const Duration(milliseconds: 450));
        state = AppAuthState(
          user: AppUser(
            id: DemoData.userId,
            email: email.isEmpty ? 'demo@halmex.app' : email,
            name: 'MT Briques',
            phone: '(21) 99999-0001',
            role: 'owner',
          ),
        );
        return true;
      }
      _suppressAuthListener = true;
      final response = await _client!.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        state = state.copyWith(
          loading: false,
          error: 'Não foi possível entrar.',
        );
        return false;
      }
      state = await _stateForAuthUser(user);
      return true;
    } catch (error) {
      state = state.copyWith(loading: false, error: friendlyError(error));
      return false;
    } finally {
      _suppressAuthListener = false;
    }
  }

  Future<CouponSignUpResult> signUpWithCoupon({
    required String name,
    required String storeName,
    required String email,
    required String password,
    required String couponCode,
  }) async {
    state = state.copyWith(
      loading: true,
      clearError: true,
      clearCouponActivationError: true,
    );
    final normalizedEmail = email.trim();
    final normalizedCode = couponCode.trim().toUpperCase();
    try {
      if (AppConfig.isDemo || _client == null) {
        await Future<void>.delayed(const Duration(milliseconds: 450));
        state = AppAuthState(
          user: AppUser(
            id: DemoData.userId,
            email: normalizedEmail.isEmpty
                ? 'demo@halmex.app'
                : normalizedEmail,
            name: name.trim().isEmpty ? 'MT Briques' : name.trim(),
            phone: '(21) 99999-0001',
            role: 'owner',
          ),
        );
        return CouponSignUpResult(activated: true, email: normalizedEmail);
      }

      _suppressAuthListener = true;
      final response = await _client!.auth.signUp(
        email: normalizedEmail,
        password: password,
        data: {
          'name': name.trim(),
          'full_name': name.trim(),
          'store_name': storeName.trim(),
          'coupon_code': normalizedCode,
        },
      );
      final user = response.user;
      if (user == null) {
        const message = 'Não foi possível criar a conta.';
        state = state.copyWith(loading: false, error: message);
        return const CouponSignUpResult(error: message);
      }
      if (response.session == null) {
        state = state.copyWith(loading: false);
        return CouponSignUpResult(
          requiresEmailConfirmation: true,
          email: normalizedEmail,
        );
      }

      final couponError = await _activatePendingCoupon(
        user,
        explicitCode: normalizedCode,
      );
      if (couponError != null) {
        try {
          await CouponRepository(_client!).cleanupFailedSignup();
        } catch (_) {
          // Se a limpeza falhar, ainda encerramos a sessão para não liberar
          // uma conta sem loja no aplicativo.
        }
        try {
          await _client!.auth.signOut();
        } catch (_) {
          // Best effort.
        }
        state = const AppAuthState();
        return CouponSignUpResult(error: couponError);
      }

      state = AppAuthState(user: await _profileFromAuth(user));
      return CouponSignUpResult(activated: true, email: normalizedEmail);
    } catch (error) {
      final message = friendlyError(error);
      state = state.copyWith(loading: false, error: message);
      return CouponSignUpResult(error: message);
    } finally {
      _suppressAuthListener = false;
    }
  }

  Future<bool> resendConfirmation(String email) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      if (AppConfig.isDemo || _client == null) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        state = state.copyWith(loading: false);
        return true;
      }
      await _client!.auth.resend(email: email.trim(), type: sb.OtpType.signup);
      state = state.copyWith(loading: false);
      return true;
    } catch (error) {
      state = state.copyWith(loading: false, error: friendlyError(error));
      return false;
    }
  }

  Future<bool> resetPassword(String email) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      if (AppConfig.isDemo || _client == null) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        state = state.copyWith(loading: false);
        return true;
      }
      await _client!.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: AppConfig.passwordResetRedirect,
      );
      state = state.copyWith(loading: false);
      return true;
    } catch (error) {
      state = state.copyWith(loading: false, error: friendlyError(error));
      return false;
    }
  }

  Future<bool> updatePassword(String password) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      if (AppConfig.isDemo || _client == null) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        state = state.copyWith(loading: false, recoveryMode: false);
        return true;
      }
      await _client!.auth.updateUser(sb.UserAttributes(password: password));
      state = state.copyWith(loading: false, recoveryMode: false);
      return true;
    } catch (error) {
      state = state.copyWith(loading: false, error: friendlyError(error));
      return false;
    }
  }

  Future<void> signOut() async {
    await _ref.read(repositoryProvider).signOut();
    if (!AppConfig.isDemo && _client != null) {
      await _client!.auth.signOut();
    }
    state = const AppAuthState();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
