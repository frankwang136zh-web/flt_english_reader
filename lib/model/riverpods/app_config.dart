import 'package:flutter_english_reader/services/db_manager.dart';
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/user_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_english_reader/model/enum_collections/app_font_size.dart';
import 'package:flutter_english_reader/model/enum_collections/app_language.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';

class AppProvider {
  static final configInit = FutureProvider.autoDispose<void>((ref) async {});
  static final config =
      StateNotifierProvider<AppConfigStateNotifier, AppConfigState>(
        (ref) => AppConfigStateNotifier(AppConfigState.creatDefault()),
      );
  static final themeMode = Provider<Brightness>((ref) {
    return ref.watch(config).themeMode;
  });
  static final isFollowSystemDarkMode = Provider<bool>((ref) {
    return ref.watch(config).isFollowSystemDarkMode;
  });
  static final fontSize = Provider<AppFontSize>((ref) {
    return ref.watch(config).fontSize;
  });
  static final allowCellularData = Provider<bool>((ref) {
    return ref.watch(config).allowCellularData;
  });
  static final hapticFeedback = Provider<bool>((ref) {
    return ref.watch(config).hapticFeedback;
  });
  static final currentLanguage = Provider<AppLanguage>((ref) {
    return ref.watch(config).currentLanguage;
  });
  static final isFollowSystemLanguage = Provider<bool>((ref) {
    return ref.watch(config).isFollowSystemLanguage;
  });
}

class AppConfigStateNotifier extends StateNotifier<AppConfigState> {
  AppConfigStateNotifier(super.state);

  void updateThemeMode(Brightness mode) {
    if (state.themeMode == mode && !state.isFollowSystemDarkMode) return;
    state = state.copyWith(themeMode: mode, isFollowSystemDarkMode: false);
    CommonStorage.getInstance()
      ..setIsDarkMode(mode == Brightness.dark)
      ..setIsFollowSystemDarkMode(false);
  }

  void updateFollowSystemDarkMode(bool followSystem) {
    final mode = followSystem
        ? WidgetsBinding.instance.platformDispatcher.platformBrightness
        : state.themeMode;
    if (followSystem == state.isFollowSystemDarkMode &&
        mode == state.themeMode) {
      return;
    }
    state = state.copyWith(
      themeMode: mode,
      isFollowSystemDarkMode: followSystem,
    );
    CommonStorage.getInstance()
      ..setIsFollowSystemDarkMode(followSystem)
      ..setIsDarkMode(mode == Brightness.dark);
  }

  void syncSystemThemeMode(Brightness mode) {
    if (!state.isFollowSystemDarkMode || state.themeMode == mode) return;
    state = state.copyWith(themeMode: mode);
  }

  void updateFontSize(AppFontSize fontSize) {
    if (state.fontSize == fontSize) return;
    state = state.copyWith(fontSize: fontSize);
    CommonStorage.getInstance().setCurrentFontSize(fontSize.storageKey);
  }

  void updateAllowCellularDataState(bool flag) {
    if (flag == state.allowCellularData) return;
    state = state.copyWith(allowCellularData: flag);
    CommonStorage.getInstance().setAllowCellularDataState(flag);
  }

  void updateHapticFeedback(bool flag) {
    if (flag == state.hapticFeedback) return;
    state = state.copyWith(hapticFeedback: flag);
    CommonStorage.getInstance().setHapticFeedback(flag);
  }

  void updateCurrentLang(AppLanguage currentLanguage) {
    if (currentLanguage == state.currentLanguage &&
        !state.isFollowSystemLanguage) {
      return;
    }
    state = state.copyWith(
      currentLanguage: currentLanguage,
      isFollowSystemLanguage: false,
    );
    CommonStorage.getInstance()
      ..setCurrentLanguage(currentLanguage.storageKey)
      ..setIsFllowSystemLanguage(false);
  }

  //传入登录之后返回的token
  Future<void> setUserInfo(UserModel userModel, String utoken) async {
    await DBManager.instance.mergeGuestArticleFavorites(
      guestOwnerId: 'guest:local',
      userOwnerId: userModel.userId,
    );

    //把token存入本地，再给provider持有
    CommonStorage.getInstance().setLoginUser(jsonEncode(userModel.toJson()));
    updateLoginStatus();
  }

  void updateLoginStatus() {
    state = state.copyWith(hasLogin: _getUserModelFromStorage() != null);
  }

  UserModel? _getUserModelFromStorage() {
    final ustr = CommonStorage.getInstance().loginUser();
    if (ustr != null) {
      try {
        final ujson = jsonDecode(ustr) as Map<String, dynamic>;
        return UserModel.fromJson(ujson);
      } catch (e) {
        return null;
      }
    } else {
      return null;
    }
  }

  void updateFollowSystemLanguage(bool followSystem) {
    if (followSystem == state.isFollowSystemLanguage) return;
    // 跟随系统时 currentLanguage 取系统语言，使界面勾选与内容语言（LocalizeStringModel）一致
    state = state.copyWith(
      isFollowSystemLanguage: followSystem,
      currentLanguage: followSystem ? AppLanguage.fromSystem() : null,
    );
    CommonStorage.getInstance().setIsFllowSystemLanguage(followSystem);
  }

  void syncSystemLanguage() {
    if (!state.isFollowSystemLanguage) return;
    final language = AppLanguage.fromSystem();
    if (language == state.currentLanguage) return;
    state = state.copyWith(currentLanguage: language);
  }
}

class AppConfigState extends Equatable {
  final Brightness themeMode;
  final bool isFollowSystemDarkMode;
  final AppFontSize fontSize;
  final bool allowCellularData;
  final bool hapticFeedback;
  final bool isFollowSystemLanguage;

  final AppLanguage currentLanguage;

  final bool hasLogin;

  const AppConfigState(
    this.themeMode,
    this.isFollowSystemDarkMode,
    this.fontSize,
    this.allowCellularData,
    this.hapticFeedback,
    this.isFollowSystemLanguage,
    this.currentLanguage,
    this.hasLogin,
  );

  const AppConfigState.create({
    required this.themeMode,
    required this.isFollowSystemDarkMode,
    required this.fontSize,
    required this.allowCellularData,
    required this.hapticFeedback,
    required this.isFollowSystemLanguage,
    required this.currentLanguage,
    required this.hasLogin,
  });

  factory AppConfigState.creatDefault() {
    final storage = CommonStorage.getInstance();
    final isFollowSystemDarkMode = storage.isFollowSystemDarkMode();
    return AppConfigState.create(
      themeMode: isFollowSystemDarkMode
          ? WidgetsBinding.instance.platformDispatcher.platformBrightness
          : storage.isDarkMode()
          ? Brightness.dark
          : Brightness.light,
      isFollowSystemDarkMode: isFollowSystemDarkMode,
      fontSize: AppFontSize.fromStorage(storage.currentFontSize()),
      allowCellularData: storage.isAllowCellularData(),
      hapticFeedback: storage.isHapticFeedback(),
      isFollowSystemLanguage: storage.isFllowSystemLanguage(),
      currentLanguage: storage.isFllowSystemLanguage()
          ? AppLanguage.fromSystem()
          : AppLanguage.fromStorage(storage.currentLanguage()),
      hasLogin: storage.loginUser() != null,
    );
  }

  AppConfigState copyWith({
    Brightness? themeMode,
    bool? isFollowSystemDarkMode,
    AppFontSize? fontSize,
    bool? allowCellularData,
    bool? hapticFeedback,
    bool? isFollowSystemLanguage,
    AppLanguage? currentLanguage,
    bool? hasLogin,
  }) {
    return AppConfigState(
      themeMode ?? this.themeMode,
      isFollowSystemDarkMode ?? this.isFollowSystemDarkMode,
      fontSize ?? this.fontSize,
      allowCellularData ?? this.allowCellularData,
      hapticFeedback ?? this.hapticFeedback,
      isFollowSystemLanguage ?? this.isFollowSystemLanguage,
      currentLanguage ?? this.currentLanguage,
      hasLogin ?? this.hasLogin,
    );
  }

  @override
  List<Object?> get props => [
    themeMode,
    isFollowSystemDarkMode,
    fontSize,
    allowCellularData,
    hapticFeedback,
    isFollowSystemLanguage,
    currentLanguage,
    hasLogin,
  ];
}
