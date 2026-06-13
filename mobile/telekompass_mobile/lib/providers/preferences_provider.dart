import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/preferences_service.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in main()',
  );
});

final preferencesServiceProvider = Provider<PreferencesService>((ref) {
  return PreferencesService(ref.watch(sharedPreferencesProvider));
});

// ─── Favoriler ───────────────────────────────────────────────────────────────

class FavoritesNotifier extends StateNotifier<Set<String>> {
  FavoritesNotifier(this._preferences) : super(_preferences.loadFavorites());

  final PreferencesService _preferences;

  bool isFavorite(String planId) => state.contains(planId);

  Future<void> toggle(String planId) async {
    if (state.contains(planId)) {
      state = {...state}..remove(planId);
    } else {
      state = {...state, planId};
    }
    await _preferences.saveFavorites(state);
  }

  Future<void> remove(String planId) async {
    if (!state.contains(planId)) {
      return;
    }
    state = {...state}..remove(planId);
    await _preferences.saveFavorites(state);
  }

  Future<void> clearAll() async {
    state = {};
    await _preferences.clearFavorites();
  }
}

final favoritesProvider =
    StateNotifierProvider<FavoritesNotifier, Set<String>>((ref) {
  return FavoritesNotifier(ref.watch(preferencesServiceProvider));
});

// ─── Bildirim tercihleri ─────────────────────────────────────────────────────

class NotificationPreferencesNotifier
    extends StateNotifier<NotificationPreferences> {
  NotificationPreferencesNotifier(this._preferences)
      : super(_preferences.loadNotificationPreferences());

  final PreferencesService _preferences;

  Future<void> update(NotificationPreferences value) async {
    state = value;
    await _preferences.saveNotificationPreferences(value);
  }

  Future<void> setPushEnabled(bool enabled) async {
    await update(state.copyWith(pushEnabled: enabled));
  }

  Future<void> setCampaignReminders(bool enabled) async {
    await update(state.copyWith(campaignReminders: enabled));
  }

  Future<void> setPriceDropAlerts(bool enabled) async {
    await update(state.copyWith(priceDropAlerts: enabled));
  }

  Future<void> setNewsUpdates(bool enabled) async {
    await update(state.copyWith(newsUpdates: enabled));
  }

  Future<void> setWeeklySummary(bool enabled) async {
    await update(state.copyWith(weeklySummary: enabled));
  }
}

final notificationPreferencesProvider = StateNotifierProvider<
    NotificationPreferencesNotifier, NotificationPreferences>((ref) {
  return NotificationPreferencesNotifier(ref.watch(preferencesServiceProvider));
});

// ─── Uygulama ayarları ───────────────────────────────────────────────────────

class AppSettingsNotifier extends StateNotifier<AppSettings> {
  AppSettingsNotifier(this._preferences)
      : super(_preferences.loadAppSettings());

  final PreferencesService _preferences;

  Future<void> update(AppSettings value) async {
    state = value;
    await _preferences.saveAppSettings(value);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await update(state.copyWith(themeMode: mode));
  }

  Future<void> setHideAnomalousPrices(bool hide) async {
    await update(state.copyWith(hideAnomalousPrices: hide));
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettings>((ref) {
  return AppSettingsNotifier(ref.watch(preferencesServiceProvider));
});

final themeModeProvider = Provider<ThemeMode>((ref) {
  return ref.watch(appSettingsProvider).themeMode;
});
