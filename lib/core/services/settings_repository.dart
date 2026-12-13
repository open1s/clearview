import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/clear_view_settings.dart';

abstract interface class SettingsRepository {
  Future<ClearViewSettings> load();
  Future<void> save(ClearViewSettings settings);
}

class SharedPreferencesSettingsRepository implements SettingsRepository {
  static const _key = 'clearview.settings.v1';

  @override
  Future<ClearViewSettings> load() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_key);
    if (encoded == null) return const ClearViewSettings();
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map<String, dynamic>) {
        return const ClearViewSettings();
      }
      final settings = ClearViewSettings.fromJson(decoded);
      return settings.isValid ? settings : const ClearViewSettings();
    } on FormatException {
      return const ClearViewSettings();
    } on TypeError {
      return const ClearViewSettings();
    }
  }

  @override
  Future<void> save(ClearViewSettings settings) async {
    final errors = settings.validate();
    if (errors.isNotEmpty) {
      throw ArgumentError.value(errors, 'settings', 'Invalid settings');
    }
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(_key, jsonEncode(settings.toJson()));
    if (!saved) throw StateError('Unable to persist ClearView settings.');
  }
}

class MemorySettingsRepository implements SettingsRepository {
  MemorySettingsRepository([this._settings = const ClearViewSettings()]);
  ClearViewSettings _settings;

  @override
  Future<ClearViewSettings> load() async => _settings;

  @override
  Future<void> save(ClearViewSettings settings) async {
    final errors = settings.validate();
    if (errors.isNotEmpty) {
      throw ArgumentError.value(errors, 'settings', 'Invalid settings');
    }
    _settings = settings;
  }
}
