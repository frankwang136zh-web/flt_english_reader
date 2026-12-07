import 'package:flutter_english_reader/services/analytics/analytics_service.dart';
import 'package:flutter_english_reader/ui/widgets/common/celebration_animation_view.dart';
import 'package:flutter_english_reader/ui/widgets/common/favorite_animation_view.dart';
import '../services/common_navigator_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/ui/main_tab_page.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/enum_collections/app_language.dart';
import '../model/riverpods/app_config.dart';
import '../utils/colors.dart';
import '../utils/common_text_theme.dart';

class AppContainer extends ConsumerStatefulWidget {
  const AppContainer({super.key});
  @override
  ConsumerState<AppContainer> createState() => _AppContainerState();
}

class _AppContainerState extends ConsumerState<AppContainer>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ref
        .read(analyticsProvider)
        ?.setForeground(state == AppLifecycleState.resumed);
  }

  @override
  void didChangePlatformBrightness() => ref
      .read(AppProvider.config.notifier)
      .syncSystemThemeMode(
        WidgetsBinding.instance.platformDispatcher.platformBrightness,
      );
  @override
  void didChangeLocales(List<Locale>? locales) =>
      ref.read(AppProvider.config.notifier).syncSystemLanguage();

  ThemeData theme(Brightness brightness) {
    final colors = AppColors(brightness);
    return ThemeData(
      brightness: brightness,
      fontFamily: 'MiSansVF',
      colorScheme: ColorScheme.fromSeed(
        seedColor: colors.brandColor,
        brightness: brightness,
        surface: colors.card,
      ),
      scaffoldBackgroundColor: colors.background,
      extensions: const [
        CommonTextTheme(
          xsmall: TextStyle(fontSize: 10),
          small: TextStyle(fontSize: 12),
          medium: TextStyle(fontSize: 14),
          large: TextStyle(fontSize: 16),
          xlarge: TextStyle(fontSize: 18),
          xxlarge: TextStyle(fontSize: 22),
          headline: TextStyle(fontSize: 32),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(AppProvider.config);
    return MaterialApp(
      navigatorKey: CommonNavigatorService.instance.navigatorKey,
      navigatorObservers: [CommonNavigatorService.instance.observer],
      title: 'English Reader',
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: config.themeMode == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      locale: config.currentLanguage.locale,
      supportedLocales: AppLanguage.values.map((language) => language.locale),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: config.fontSize.textScaler),
        child: Stack(
          fit: StackFit.expand,
          children: [
            child!,
            const FavoriteAnimationView(),
            const CelebrationAnimationView(),
          ],
        ),
      ),
      home: const MainTabPage(),
    );
  }
}
