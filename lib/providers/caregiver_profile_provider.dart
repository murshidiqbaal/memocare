import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/caregiver.dart';
import '../data/repositories/caregiver_repository.dart';
import 'service_providers.dart'; // Add import to access the provider

// Provider is now in service_providers.dart

import 'package:memocare/features/auth/providers/auth_provider.dart';

/// Async Provider for the Caregiver Profile
final caregiverProfileProvider =
    StateNotifierProvider.autoDispose<CaregiverProfileNotifier, AsyncValue<Caregiver?>>(
        (ref) {
  // Watch currentUserProvider so this notifier is torn down and rebuilt 
  // immediately if the authentication state changes (e.g. sign in/out).
  ref.watch(currentUserProvider);
  return CaregiverProfileNotifier(ref.read(caregiverRepositoryProvider));
});

class CaregiverProfileNotifier extends StateNotifier<AsyncValue<Caregiver?>> {
  final CaregiverRepository _repository;

  CaregiverProfileNotifier(this._repository)
      : super(const AsyncValue.loading()) {
    loadProfile();
  }

  Future<void> loadProfile() async {
    state = const AsyncValue.loading();
    try {
      final profile = await _repository.getMyCaregiverProfile();
      state = AsyncValue.data(profile);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> upsertProfile(Caregiver caregiver) async {
    try {
      final current = state.valueOrNull;
      if (current != null) {
        state = AsyncValue.data(caregiver.copyWith(fullName: current.fullName));
      }

      await _repository.upsertCaregiverProfile(caregiver);
      await loadProfile(); // Refresh from server
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<String> uploadPhoto(File file) async {
    try {
      final url = await _repository.uploadProfilePhoto(file);
      return url;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> toggleNotifications(bool enabled) async {
    final currentProfile = state.value;
    if (currentProfile == null) return;

    final updated = currentProfile.copyWith(notificationEnabled: enabled);
    await upsertProfile(updated);
  }
}
