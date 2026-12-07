import 'common_storage.dart';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final articleSettingsProvider = StateProvider<ArticleSettings>(
  (ref) => ArticleSettingsStorage.read(),
);

class ArticleSettings {
  ArticleSettings({
    this.fontSizeIndex = 1,
    this.eyeProtection = false,
    this.lineHeightIndex = 0,
  });

  int fontSizeIndex;
  bool eyeProtection;
  int lineHeightIndex;

  double get lineHeight => const [1.0, 1.2, 1.5, 2.0][lineHeightIndex];
}

class ArticleSettingsStorage {
  static const _key = 'article_reader_settings';

  static ArticleSettings read() {
    try {
      final raw = CommonStorage.getInstance().get<String>(_key);
      if (raw == null) return ArticleSettings();
      final data = jsonDecode(raw) as Map<String, dynamic>;
      int index(dynamic value, int fallback) =>
          value is int && value >= 0 && value <= 3 ? value : fallback;
      return ArticleSettings(
        fontSizeIndex: index(data['fontSizeIndex'], 1),
        eyeProtection: data['eyeProtection'] == true,
        lineHeightIndex: index(data['lineHeightIndex'], 0),
      );
    } catch (_) {
      return ArticleSettings();
    }
  }

  static Future<void> save(ArticleSettings settings) async {
    final storage = await CommonStorage.preInit();
    final saved = await storage.prefs!.setString(
      _key,
      jsonEncode({
        'fontSizeIndex': settings.fontSizeIndex,
        'eyeProtection': settings.eyeProtection,
        'lineHeightIndex': settings.lineHeightIndex,
      }),
    );
    if (!saved) throw StateError('Unable to save article settings');
  }
}
