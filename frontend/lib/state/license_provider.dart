import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/errors/app_error.dart';
import '../data/database/app_database.dart';
import '../data/models/app_models.dart';
import 'backend_providers.dart';

enum LicenseTier { free, premium }

enum LicensePlan { none, monthly, annual, lifetime }

enum PdfFeature {
  merge,
  split,
  compressBasic,
  compressAdvanced,
  rotate,
  pageManagerBasic,
  pageManagerAdvanced,
  extractPages,
  deletePages,
  pdfToImages,
  imagesToPdf,
  pdfToWord,
  pdfToExcel,
  pdfToPowerPoint,
  advancedEditing,
  watermark,
  securityPassword,
  pdfComparison,
  ocr,
  batchProcessing,
  metadataBatch,
}

class LicenseState {
  final LicenseTier tier;
  final LicensePlan plan;
  final String? licenseKey;
  final DateTime? expiryDate;
  final bool isTrialActive;

  const LicenseState({
    this.tier = LicenseTier.free,
    this.plan = LicensePlan.none,
    this.licenseKey,
    this.expiryDate,
    this.isTrialActive = false,
  });

  /// True only when a Pro license/demo is active.
  bool get isPremium => tier == LicenseTier.premium;

  /// Features that belong to the 15 Pro modules of the checklist.
  static const Set<PdfFeature> proFeatures = {
    PdfFeature.compressAdvanced,
    PdfFeature.pageManagerAdvanced,
    PdfFeature.pdfToWord,
    PdfFeature.pdfToExcel,
    PdfFeature.pdfToPowerPoint,
    PdfFeature.advancedEditing,
    PdfFeature.pdfComparison,
    PdfFeature.ocr,
    PdfFeature.batchProcessing,
    PdfFeature.metadataBatch,
  };

  /// Free modules are 01–35, Pro modules are 36–50.
  static const int freeModuleCount = 35;
  static const int totalModuleCount = 50;

  bool canAccess(PdfFeature feature) {
    if (isPremium) return true;
    return !proFeatures.contains(feature);
  }

  bool canAccessModule({required bool isPro}) => !isPro || isPremium;

  String get planLabel {
    if (!isPremium) return 'Free';
    switch (plan) {
      case LicensePlan.monthly:
        return 'Pro Monthly';
      case LicensePlan.annual:
        return 'Pro Annual';
      case LicensePlan.lifetime:
        return 'Pro Lifetime';
      case LicensePlan.none:
        return 'Pro';
    }
  }

  LicenseState copyWith({
    LicenseTier? tier,
    LicensePlan? plan,
    String? licenseKey,
    DateTime? expiryDate,
    bool? isTrialActive,
  }) {
    return LicenseState(
      tier: tier ?? this.tier,
      plan: plan ?? this.plan,
      licenseKey: licenseKey ?? this.licenseKey,
      expiryDate: expiryDate ?? this.expiryDate,
      isTrialActive: isTrialActive ?? this.isTrialActive,
    );
  }
}

class LicenseNotifier extends Notifier<LicenseState> {
  static const _tierKey = 'license_tier';
  static const _planKey = 'license_plan';
  static const _licenseKey = 'license_key';

  /// Set once the user changes the license in this session so a slow stored
  /// license read can never overwrite an explicit demo / activation change.
  bool _mutated = false;

  @override
  LicenseState build() {
    unawaited(_loadStoredLicense());
    return const LicenseState();
  }

  Future<void> _persist(String tier, String plan, String key) async {
    try {
      await AppDatabase.instance.setPreference(_tierKey, tier);
      await AppDatabase.instance.setPreference(_planKey, plan);
      await AppDatabase.instance.setPreference(_licenseKey, key);
    } catch (e) {
      // Persistence is best-effort (e.g. on platforms without local storage).
      debugPrint('Unable to persist license preference: $e');
    }
  }

  Future<void> _loadStoredLicense() async {
    try {
      final tierStr = await AppDatabase.instance.getPreference(_tierKey);
      final planStr = await AppDatabase.instance.getPreference(_planKey);
      final keyStr = await AppDatabase.instance.getPreference(_licenseKey);

      if (_mutated) return;
      if (tierStr == 'premium') {
        LicensePlan plan = LicensePlan.annual;
        if (planStr == 'monthly') plan = LicensePlan.monthly;
        if (planStr == 'lifetime') plan = LicensePlan.lifetime;
        if (planStr == 'none') plan = LicensePlan.none;

        state = state.copyWith(
          tier: LicenseTier.premium,
          plan: plan,
          licenseKey: keyStr ?? 'READNEXT-LIFETIME-ALL',
        );
      }
    } catch (e) {
      debugPrint('Error loading license preference: $e');
    }
  }

  /// Validates and activates a Pro license key.
  ///
  /// Accepted formats: `READNEXT-XXXX-XXXX`, keys containing `PRO` / `VIP`,
  /// or any key of at least 8 characters.
  Future<bool> activateLicense(
    String key, {
    LicensePlan plan = LicensePlan.annual,
  }) async {
    final clean = key.trim().toUpperCase();
    if (clean.isEmpty) return false;

    final isValid =
        clean.startsWith('READNEXT') ||
        clean.contains('PRO') ||
        clean.contains('VIP') ||
        clean.length >= 8;
    if (!isValid) return false;

    _mutated = true;
    state = state.copyWith(
      tier: LicenseTier.premium,
      plan: plan,
      licenseKey: clean,
    );
    // Persist in the background so the UI never blocks on platform storage.
    unawaited(_persist('premium', plan.name, clean));
    return true;
  }

  /// Enables the instant demo Pro license, or switches back to Free.
  Future<void> setDemoPremium(bool enable) async {
    _mutated = true;
    if (enable) {
      state = state.copyWith(
        tier: LicenseTier.premium,
        plan: LicensePlan.lifetime,
        licenseKey: 'DEMO-PREMIUM-UNLOCKED',
      );
      unawaited(
        _persist('premium', LicensePlan.lifetime.name, 'DEMO-PREMIUM-UNLOCKED'),
      );
    } else {
      state = const LicenseState(
        tier: LicenseTier.free,
        plan: LicensePlan.none,
      );
      unawaited(_persist('free', LicensePlan.none.name, ''));
    }
  }

  Future<void> setFreeTier() async {
    await setDemoPremium(false);
  }

  /// Processes a dummy payment (success or simulated failure) and updates both
  /// backend REST API (when online) and local SQLite subscription state.
  Future<SubscriptionModel?> upgradeWithDummyPayment({
    required String paymentMethod,
    bool simulateFailure = false,
    LicensePlan plan = LicensePlan.annual,
  }) async {
    final userId = ref.read(activeUserIdProvider);
    final api = ref.read(apiClientProvider);
    final repo = ref.read(libraryRepoProvider);
    final durationDays = switch (plan) {
      LicensePlan.monthly => 30,
      LicensePlan.annual => 365,
      LicensePlan.lifetime => 36500,
      LicensePlan.none => 30,
    };

    if (api.hasToken) {
      try {
        await api.postJson('/v1/subscription/upgrade', {
          'testPaymentMethod': paymentMethod,
          'simulateFailure': simulateFailure,
          'durationDays': durationDays,
        });
      } on AppError {
        // Record failure locally too when simulated or rejected by backend
        if (userId != null) {
          try {
            await repo.upgradeToPro(
              userId,
              paymentMethod: paymentMethod,
              simulateFailure: true,
              durationDays: durationDays,
            );
          } catch (_) {}
        }
        rethrow;
      } catch (_) {
        // Fall through to local offline simulation if network is unreachable
      }
    }

    SubscriptionModel? sub;
    if (userId != null) {
      try {
        sub = await repo.upgradeToPro(
          userId,
          paymentMethod: paymentMethod,
          simulateFailure: simulateFailure,
          durationDays: durationDays,
        );
      } catch (e) {
        if (simulateFailure || paymentMethod.toUpperCase().contains('FAIL')) {
          rethrow;
        }
      }
    } else if (simulateFailure || paymentMethod.toUpperCase().contains('FAIL')) {
      throw Exception('Test payment declined ($paymentMethod). Plan unchanged.');
    }

    _mutated = true;
    final key = sub?.paymentRef ?? 'TESTPAY-${plan.name.toUpperCase()}';
    state = state.copyWith(
      tier: LicenseTier.premium,
      plan: plan,
      licenseKey: key,
      expiryDate: sub?.expiresAt != null
          ? DateTime.fromMillisecondsSinceEpoch(sub!.expiresAt!)
          : null,
    );
    unawaited(_persist('premium', plan.name, key));
    return sub;
  }

  /// Downgrades from Pro back to Free while preserving all user documents,
  /// folders, bookmarks, notes, and annotations.
  Future<void> downgradeToFreePlan({String? reason}) async {
    final userId = ref.read(activeUserIdProvider);
    final api = ref.read(apiClientProvider);
    final repo = ref.read(libraryRepoProvider);

    if (api.hasToken) {
      try {
        await api.postJson('/v1/subscription/downgrade', {
          'reason': reason ?? 'User switched to Free plan',
        });
      } catch (_) {}
    }

    if (userId != null) {
      try {
        await repo.downgradeToFree(
          userId,
          reason: reason ?? 'Downgraded to Free (all user data preserved)',
        );
      } catch (_) {}
    }
    await setFreeTier();
  }

  Future<void> syncPlanFromServer(String planName) async {
    final normalized = planName.trim().toUpperCase();
    _mutated = true;
    if (normalized == 'PRO') {
      state = state.copyWith(
        tier: LicenseTier.premium,
        plan: state.plan == LicensePlan.none ? LicensePlan.annual : state.plan,
        licenseKey: state.licenseKey ?? 'READNEXT-PRO-SYNCED',
      );
      unawaited(_persist('premium', state.plan.name, state.licenseKey!));
    } else {
      state = const LicenseState(
        tier: LicenseTier.free,
        plan: LicensePlan.none,
      );
      unawaited(_persist('free', LicensePlan.none.name, ''));
    }
  }
}

final licenseProvider = NotifierProvider<LicenseNotifier, LicenseState>(() {
  return LicenseNotifier();
});
