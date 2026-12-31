import 'dart:convert';
import 'settings_service.dart';

/// Pure local JSON backup & restore for user worship data (no cloud, no extra permissions).
class BackupService {
  static const int schemaVersion = 1;

  static String createBackupJson({
    required SettingsService settings,
  }) {
    final payload = {
      'app': 'TAAA',
      'schemaVersion': schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': settings.exportData(),
    };
    return jsonEncode(payload);
  }

  static Future<void> restoreFromJson({
    required String rawJson,
    required SettingsService settings,
  }) async {
    final decoded = jsonDecode(rawJson.trim());
    if (decoded is! Map<String, dynamic> || decoded['app'] != 'TAAA') {
      throw const FormatException('ملف النسخة الاحتياطية غير صالح.');
    }
    final settingsData = decoded['settings'];
    if (settingsData is Map<String, dynamic>) {
      await settings.importData(settingsData);
    }
  }
}
