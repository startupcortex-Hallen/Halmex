import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../config/app_config.dart';
import '../data/demo_data.dart';
import '../errors/app_exception.dart';
import '../models/app_user.dart';
import 'app_providers.dart';

class AppAuthState {
  const AppAuthState({
    this.user,
    this.loading = false,
    this.error,
    this.recoveryMode = false,
  });

  final AppUser? user;
  final bool loading;
  final String? error;
  final bool recoveryMode;

  bool get isAuthenticated => user != null;

  AppAuthState copyWith({
    AppUser? user,
    bool? loading,
    String? error,
    bool? recoveryMode,
    bool clearUser = false,
    bool clearError = false,
  }) {
    return AppAuthState(
      user: clearUser ? null : (user ?? this.user),
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      recoveryMode: recoveryMode ?? this.recoveryMode,
    );
  }
}

class AuthController extends StateNotifier<AppAuthState> {
  AuthController(this._ref) : super(const AppAuthState(loading: true)) {
    _init();
  }

  final Ref _ref;
  StreamSubscription<sb.AuthState>? _subscription;

  sb.SupabaseClient? get _client => _ref.read(supabaseClientProvider);

  Future<void> _init() async {
    if (AppConfig.isDemo || _client == null) {
      state = const AppAuthState();
      return;
    }

    final current = _client!.auth.currentUser;
    if (current != null) {
      state = AppAuthState(user: await _profileFromAuth(current));
    } else {
      state = const AppAuthState();
    }

    _subscription = _client!.auth.onAuthStateChange.listen((event) async {
      final user = event.session?.user;
      if (user == null) {
        state = const AppAuthState();
        return;
      }
      final profile = await _profileFromAuth(user);
      state = AppAuthState(
        user: profile,
        recoveryMode: event.event == sb.AuthChangeEvent.passwordRecovery,
      );
    });
  }

  Future<AppUser> _profileFromAuth(sb.User user) async {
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
          name: row['name'] as String? ?? user.userMetadata?['name'] as String? ?? 'Usuário',
          phone: row['phone'] as String?,
          avatarUrl: row['avatar_url'] as String?,
          role: row['role'] as String? ?? 'owner',
          isPlatformAdmin: row['is_platform_admin'] as bool? ?? false,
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
    );
  }

  Future<bool> signIn(String email, String password) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      if (AppConfig.isDemo || _client == null) {
        await Future<void>.delayed(const Duration(milliseconds: 450));
        state = AppAuthState(
          user: AppUser(
            id: DemoData.userId,
            email: email.isEmpty ? 'demo@briquepro.app' : email,
            name: 'MT Briques',
            phone: '(21) 99999-0001',
            role: 'owner',
          ),
        );
        return true;
      }
      final response = await _client!.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        state = state.copyWith(loading: false, error: 'Não foi possível entrar.');
        return false;
      }
      state = AppAuthState(user: await _profileFromAuth(user));
      return true;
    } catch (error) {
      state = state.copyWith(loading: false, error: friendlyError(error));
      return false;
    }
  }

  Future<bool> signUp(String name, String email, String password) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      if (AppConfig.isDemo || _client == null) {
        await Future<void>.delayed(const Duration(milliseconds: 450));
        state = AppAuthState(
          user: AppUser(
            id: DemoData.userId,
            email: email,
            name: name.isEmpty ? 'Minha loja' : name,
            role: 'owner',
          ),
        );
        await _syncStoreName(name);
        return true;
      }
      final response = await _client!.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'name': name.trim()},
      );
      if (response.session == null) {
        state = state.copyWith(
          loading: false,
          error: 'Cadastro criado. Verifique seu e-mail para confirmar a conta antes de entrar.',
        );
        return false;
      }
      final user = response.user;
      if (user == null) {
        state = state.copyWith(loading: false, error: 'Não foi possível criar a conta.');
        return false;
      }
      state = AppAuthState(user: await _profileFromAuth(user));
      await _syncStoreName(name);
      return true;
    } catch (error) {
      state = state.copyWith(loading: false, error: friendlyError(error));
      return false;
    }
  }

  Future<void> _syncStoreName(String name) async {
    if (name.trim().isEmpty) return;
    try {
      final repository = _ref.read(repositoryProvider);
      final store = await repository.getStore();
      await repository.updateStore(
        store.copyWith(name: name.trim(), ownerName: name.trim()),
      );
      _ref.invalidate(storeProvider);
    } catch (_) {
      // A store may not exist yet (e.g. e-mail confirmation pending).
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
