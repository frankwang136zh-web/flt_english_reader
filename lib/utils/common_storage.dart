import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CommonStorage {
  static const _searchHistoryKey = 'search_history_keywords';
  static const _loginUserKey = 'login_user';
  static const _articleLevelKey = 'article_level';

  SharedPreferences? prefs;
  final ValueNotifier<int> ownerChanges = ValueNotifier(0);

  String currentOwnerId() {
    final saved = loginUser();
    if (saved != null) {
      try {
        final id = (jsonDecode(saved) as Map<String, dynamic>)['userId'];
        if (id is String && id.trim().isNotEmpty) return id;
      } catch (_) {}
    }
    return 'guest:local';
  }

  CommonStorage._() {
    init();
  }

  static CommonStorage? _instance;

  CommonStorage._pre(this.prefs);

  ///预初始化，防止在使用get时，prefs还未完成初始化
  static Future<CommonStorage> preInit() async {
    if (_instance == null) {
      var prefs = await SharedPreferences.getInstance();
      _instance = CommonStorage._pre(prefs);
    }
    return _instance!;
  }

  static CommonStorage getInstance() {
    _instance ??= CommonStorage._();
    return _instance!;
  }

  void init() async {
    prefs ??= await SharedPreferences.getInstance();
  }

  void setString(String key, String value) {
    prefs?.setString(key, value);
  }

  void setDouble(String key, double value) {
    prefs?.setDouble(key, value);
  }

  void setInt(String key, int value) {
    prefs?.setInt(key, value);
  }

  void setBool(String key, bool value) {
    prefs?.setBool(key, value);
  }

  void setStringList(String key, List<String> value) {
    prefs?.setStringList(key, value);
  }

  void remove(String key) {
    prefs?.remove(key);
  }

  T? get<T>(String key) {
    var result = prefs?.get(key);
    if (result != null) {
      return result as T;
    }
    return null;
  }

  String getBankListUpdateDate() {
    final value = prefs?.get('BANK_LIST_UPDATE_DATE');
    return value == null ? "" : value.toString();
  }

  ///判断是否第一次运行
  bool isFirstRun() {
    final value = prefs?.get(('APP_CONFIG_FIRST_RUN'));
    return (value == null || value == true) ? true : false;
  }

  void setNotFirstRun() {
    prefs?.setBool('APP_CONFIG_FIRST_RUN', false);
  }

  bool isAllowCellularData() {
    final value = prefs?.get(('is_allow_cellular_data'));
    return (value == null || value == true) ? true : false;
  }

  void setAllowCellularDataState(bool newValue) {
    prefs?.setBool('is_allow_cellular_data', newValue);
  }

  /// 点击震动反馈，默认开
  bool isHapticFeedback() => prefs?.getBool('is_haptic_feedback') ?? true;

  void setHapticFeedback(bool newValue) {
    prefs?.setBool('is_haptic_feedback', newValue);
  }

  bool isFllowSystemLanguage() {
    final value = prefs?.get(('is_follow_system_language'));
    return (value == null || value == true) ? true : false;
  }

  void setIsFllowSystemLanguage(bool newValue) {
    prefs?.setBool('is_follow_system_language', newValue);
  }

  String? currentLanguage() {
    return prefs?.getString('current_language');
  }

  void setCurrentLanguage(String language) {
    prefs?.setString('current_language', language);
  }

  /// 没有设置时使用 CEFR A1。
  String currentArticleLevel() {
    final level = prefs?.getString(_articleLevelKey);
    return const ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'].contains(level)
        ? level!
        : 'A1';
  }

  void setCurrentArticleLevel(String level) {
    prefs?.setString(_articleLevelKey, level);
  }

  String? currentFontSize() {
    return prefs?.getString('current_font_size');
  }

  void setCurrentFontSize(String fontSize) {
    prefs?.setString('current_font_size', fontSize);
  }

  /// 已登录用户（UserModel JSON），未登录为 null
  String? loginUser() {
    return prefs?.getString(_loginUserKey);
  }

  void setLoginUser(String? userJson) {
    if (userJson == null) {
      prefs?.remove(_loginUserKey);
    } else {
      prefs?.setString(_loginUserKey, userJson);
    }
    ownerChanges.value++;
  }

  bool isFollowSystemDarkMode() {
    final value = prefs?.get(('is_follow_system_dark_mode'));
    return (value == null || value == true) ? true : false;
  }

  void setIsFollowSystemDarkMode(bool newValue) {
    prefs?.setBool('is_follow_system_dark_mode', newValue);
  }

  bool isDarkMode() {
    return prefs?.getBool('is_dark_mode') ?? false;
  }

  void setIsDarkMode(bool newValue) {
    prefs?.setBool('is_dark_mode', newValue);
  }

  void insertSearchHistoryKeyowrd(String keyword) {
    final normalizedKeyword = keyword.trim();
    if (normalizedKeyword.isEmpty) return;

    final keywords = getAllSearchHistoryKeyword();
    keywords.removeWhere((value) => value == normalizedKeyword);
    keywords.insert(0, normalizedKeyword);
    prefs?.setStringList(_searchHistoryKey, keywords);
  }

  List<String> getAllSearchHistoryKeyword() {
    return List<String>.of(prefs?.getStringList(_searchHistoryKey) ?? []);
  }

  void deleteHistoryKeyword(String keyword) {
    final normalizedKeyword = keyword.trim();
    if (normalizedKeyword.isEmpty) return;

    final keywords = getAllSearchHistoryKeyword();
    final originalLength = keywords.length;
    keywords.removeWhere((value) => value == normalizedKeyword);
    if (keywords.length == originalLength) return;

    prefs?.setStringList(_searchHistoryKey, keywords);
  }

  void cleanSearchHistoryKeyword() {
    prefs?.remove(_searchHistoryKey);
  }
}
