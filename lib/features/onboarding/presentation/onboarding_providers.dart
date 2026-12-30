import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/onboarding_storage.dart';

/// Injectable storage provider for onboarding completion state.
///
/// Defaults to [FileOnboardingStorage] (`onboarding_v1.done` inside the
/// application support directory). Override with [InMemoryOnboardingStorage]
/// in widget and integration tests.
final onboardingStorageProvider = Provider<OnboardingStorage>(
  (ref) => FileOnboardingStorage(),
);

/// Reactive onboarding completion controller backed by [onboardingStorageProvider].
class OnboardingCompletedNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final storage = ref.watch(onboardingStorageProvider);
    return storage.isCompleted();
  }

  Future<void> complete() async {
    final storage = ref.read(onboardingStorageProvider);
    await storage.markCompleted();
    state = const AsyncData<bool>(true);
  }

  Future<void> reset() async {
    final storage = ref.read(onboardingStorageProvider);
    await storage.reset();
    state = const AsyncData<bool>(false);
  }
}

final onboardingCompletedProvider =
    AsyncNotifierProvider<OnboardingCompletedNotifier, bool>(
  OnboardingCompletedNotifier.new,
);
