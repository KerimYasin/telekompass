import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Yerel bildirim tercihleri.
class NotificationPreferences {
  final bool pushEnabled;
  final bool campaignReminders;
  final bool priceDropAlerts;
  final bool newsUpdates;
  final bool weeklySummary;

  const NotificationPreferences({
    this.pushEnabled = true,
    this.campaignReminders = true,
    this.priceDropAlerts = true,
    this.newsUpdates = false,
    this.weeklySummary = true,
  });

  NotificationPreferences copyWith({
    bool? pushEnabled,
    bool? campaignReminders,
    bool? priceDropAlerts,
    bool? newsUpdates,
    bool? weeklySummary,
  }) {
    return NotificationPreferences(
      pushEnabled: pushEnabled ?? this.pushEnabled,
      campaignReminders: campaignReminders ?? this.campaignReminders,
      priceDropAlerts: priceDropAlerts ?? this.priceDropAlerts,
      newsUpdates: newsUpdates ?? this.newsUpdates,
      weeklySummary: weeklySummary ?? this.weeklySummary,
    );
  }

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    return NotificationPreferences(
      pushEnabled: json['push_enabled'] as bool? ?? true,
      campaignReminders: json['campaign_reminders'] as bool? ?? true,
      priceDropAlerts: json['price_drop_alerts'] as bool? ?? true,
      newsUpdates: json['news_updates'] as bool? ?? false,
      weeklySummary: json['weekly_summary'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'push_enabled': pushEnabled,
        'campaign_reminders': campaignReminders,
        'price_drop_alerts': priceDropAlerts,
        'news_updates': newsUpdates,
        'weekly_summary': weeklySummary,
      };
}

/// Uygulama geneli ayarlar.
class AppSettings {
  final ThemeMode themeMode;
  final bool hideAnomalousPrices;

  const AppSettings({
    this.themeMode = ThemeMode.dark,
    this.hideAnomalousPrices = true,
  });

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? hideAnomalousPrices,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      hideAnomalousPrices: hideAnomalousPrices ?? this.hideAnomalousPrices,
    );
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final themeIndex = json['theme_mode'] as int? ?? ThemeMode.dark.index;
    final safeIndex = themeIndex.clamp(0, ThemeMode.values.length - 1);
    return AppSettings(
      themeMode: ThemeMode.values[safeIndex],
      hideAnomalousPrices: json['hide_anomalous_prices'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'theme_mode': themeMode.index,
        'hide_anomalous_prices': hideAnomalousPrices,
      };
}

/// [SharedPreferences] üzerinden favoriler, bildirim ve uygulama ayarlarını saklar.
class PreferencesService {
  static const _favoritesKey = 'favorite_plan_ids';
  static const _notificationsKey = 'notification_preferences';
  static const _settingsKey = 'app_settings';

  final SharedPreferences _prefs;

  PreferencesService(this._prefs);

  Set<String> loadFavorites() {
    return (_prefs.getStringList(_favoritesKey) ?? []).toSet();
  }

  Future<void> saveFavorites(Set<String> ids) async {
    await _prefs.setStringList(_favoritesKey, ids.toList());
  }

  NotificationPreferences loadNotificationPreferences() {
    final raw = _prefs.getString(_notificationsKey);
    if (raw == null) {
      return const NotificationPreferences();
    }

    try {
      return NotificationPreferences.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return const NotificationPreferences();
    }
  }

  Future<void> saveNotificationPreferences(
    NotificationPreferences preferences,
  ) async {
    await _prefs.setString(_notificationsKey, jsonEncode(preferences.toJson()));
  }

  AppSettings loadAppSettings() {
    final raw = _prefs.getString(_settingsKey);
    if (raw == null) {
      return const AppSettings();
    }

    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveAppSettings(AppSettings settings) async {
    await _prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  Future<void> clearFavorites() async {
    await _prefs.remove(_favoritesKey);
  }
}
