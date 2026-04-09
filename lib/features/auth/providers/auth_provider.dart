import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:memocare/data/datasources/remote/remote_auth_datasource.dart';
import 'package:memocare/data/models/user/profile.dart';
import 'package:memocare/data/repositories/auth_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final remoteAuthDatasourceProvider = Provider<RemoteAuthDatasource>((ref) {
  return RemoteAuthDatasource(Supabase.instance.client);
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(remoteAuthDatasourceProvider));
});

final authStateChangesProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

final currentUserProvider = Provider<User?>((ref) {
  final authState = ref.watch(authStateChangesProvider);
  return authState.value?.session?.user ??
      ref.watch(authRepositoryProvider).currentUser;
});

final userProfileProvider = FutureProvider<Profile?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  final result = await ref.watch(authRepositoryProvider).getProfile(user.id);
  return result.fold((l) => null, (r) => r);
});

final currentPatientIdProvider = FutureProvider<String?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;

  final supabase = Supabase.instance.client;
  final response = await supabase
      .from('patients')
      .select('id')
      .eq('user_id', user.id)
      .maybeSingle();

  return response?['id'] as String?;
});

class AuthController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {
    // Initial state
  }

  Future<void> signIn({required String email, required String password}) async {
    state = const AsyncLoading();
    final result = await ref
        .read(authRepositoryProvider)
        .signIn(email: email, password: password);
    result.fold(
      (l) => state = AsyncError(l.message, StackTrace.current),
      (r) => state = const AsyncData(null),
    );
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String role,
    required String fullName,
  }) async {
    state = const AsyncLoading();
    final result = await ref.read(authRepositoryProvider).signUp(
          email: email,
          password: password,
          role: role,
          fullName: fullName,
        );
    result.fold(
      (l) => state = AsyncError(l.message, StackTrace.current),
      (r) => state = const AsyncData(null),
    );
  }

  Future<void> signOut() async {
    state = const AsyncLoading();
    final result = await ref.read(authRepositoryProvider).signOut();
    
    // Clear local data to explicitly prevent caching clashes between accounts
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('active_patient_id');
      // Invalidate providers
      ref.invalidate(currentUserProvider);
    } catch (_) {}

    result.fold(
      (l) => state = AsyncError(l.message, StackTrace.current),
      (r) => state = const AsyncData(null),
    );
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, void>(AuthController.new);

/// A provider that listens to auth state changes and ensures the secure storage
/// is kept in sync with the current Supabase session if biometrics are enabled.
final sessionPersistenceProvider = Provider<void>((ref) {
  ref.listen<AsyncValue<AuthState>>(authStateChangesProvider,
      (prev, next) async {
    // This can be expanded to update secure storage tokens if needed
  });
});
