import 'package:flutter/widgets.dart';

enum AppLanguage {
  zhHans(
    locale: Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    storageKey: 'zh_Hans',
  ),
  zhHant(
    locale: Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    storageKey: 'zh_Hant',
  ),
  english(locale: Locale('en'), storageKey: 'en');

  const AppLanguage({required this.locale, required this.storageKey});

  final Locale locale;
  final String storageKey;

  static AppLanguage fromStorage(String? value) {
    return values.firstWhere(
      (language) => language.storageKey == value,
      orElse: () => zhHans,
    );
  }

  /// 按系统首选语言列表解析 App 语言，规则与 MaterialApp 的 localeListResolutionCallback 一致
  static AppLanguage fromSystem() {
    for (final locale in WidgetsBinding.instance.platformDispatcher.locales) {
      if (locale.languageCode == 'en' || locale.languageCode == 'zh') {
        return fromLocale(locale);
      }
    }
    return english;
  }

  static AppLanguage fromLocale(Locale locale) {
    if (locale.languageCode == 'en') {
      return english;
    }

    if (locale.languageCode == 'zh') {
      final countryCode = locale.countryCode?.toUpperCase();
      final usesTraditionalChinese =
          locale.scriptCode == 'Hant' ||
          countryCode == 'TW' ||
          countryCode == 'HK' ||
          countryCode == 'MO';
      return usesTraditionalChinese ? zhHant : zhHans;
    }

    return english;
  }
}
