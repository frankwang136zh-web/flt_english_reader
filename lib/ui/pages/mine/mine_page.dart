import 'package:flutter_english_reader/ui/pages/debug/analytics_debug_page.dart';
import 'package:flutter_english_reader/services/local_auth_service.dart';
import 'dart:convert';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'login/login_page.dart';
import 'package:flutter_english_reader/ui/pages/mine/reading_history_page.dart';
import 'package:flutter_english_reader/services/common_navigator_service.dart';
import 'package:flutter_english_reader/ui/pages/mine/new_words_notebook_page.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_list_cell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_opacity_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_navigation_bar.dart';
import 'package:flutter_english_reader/utils/assets.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

class MinePage extends ConsumerStatefulWidget {
  const MinePage({super.key});

  @override
  ConsumerState<MinePage> createState() => _MinePageState();
}

class _MinePageState extends ConsumerState<MinePage> {
  bool _loggingOut = false;

  Future<void> _logout() async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      await LocalAuthService.logout();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('登出失败，请重试')));
      }
    } finally {
      if (mounted) {
        ref.read(AppProvider.config.notifier).updateLoginStatus();
        setState(() => _loggingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors colors = AppColors.colorWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    AppAssets assets = AppAssets.assetsWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    return Material(color: colors.background, child: _main(colors, assets));
  }

  Widget _main(AppColors colors, AppAssets assets) {
    final sizes = AppSizes.of(context);
    return SizedBox(
      width: sizes.screenWidth,
      height: sizes.screenHeight,
      child: Stack(
        children: [
          Padding(
            padding: .symmetric(horizontal: sizes.pageHorizontalPadding),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: sizes.safeTop + sizes.navigationBarHeight + 10,
                  ),
                ),
                SliverToBoxAdapter(
                  child: _profileSectionView(
                    colors,
                    ref.watch(AppProvider.config).hasLogin,
                  ),
                ),
                SliverToBoxAdapter(
                  child: CommonRoundedContainer(
                    margin: .only(top: 15),
                    backgroundColor: colors.card,
                    child: Column(
                      children: [
                        CommonListCell(
                          onPressed: () => CommonNavigatorService.instance.push(
                            const ReadingHistoryPage(),
                          ),
                          title: '阅读记录',
                          icon: Icons.history_rounded,
                        ),
                        CommonListCell(
                          onPressed: () {
                            CommonNavigatorService.instance.push(
                              NewWordsNotebookPage(),
                            );
                          },
                          title: '生词本',
                          icon: Icons.book_outlined,
                        ),
                        CommonListCell(title: '习题本', icon: Icons.book_outlined),
                        CommonListCell(
                          title: '埋点与阅读漏斗',
                          icon: Icons.analytics_outlined,
                          onPressed: () => CommonNavigatorService.instance.push(
                            const AnalyticsDebugPage(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 15)),
                SliverToBoxAdapter(
                  child: CommonRoundedContainer(
                    backgroundColor: colors.card,
                    child: const Column(
                      children: [
                        CommonListCell(
                          title: '设置',
                          icon: Icons.settings_outlined,
                        ),
                        CommonListCell(
                          title: '隐私和协议',
                          icon: Icons.info_outline_rounded,
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height:
                        sizes.safeBottom + sizes.bottomNavigationBarHeight + 30,
                  ),
                ),
              ],
            ),
          ),
          Align(
            alignment: .topCenter,
            child: LiquidGlassScrollEdge(
              height: sizes.navigationBarHeight + sizes.safeTop,
              edge: .top,
              color: colors.background,
            ),
          ),
          Align(
            alignment: .topCenter,
            child: CommonNavigationBar(leadingTitle: "我的"),
          ),
        ],
      ),
    );
  }

  Widget _profileSectionView(AppColors colors, bool hasLogin) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (hasLogin) {
          final raw = CommonStorage.getInstance().loginUser();
          final user = raw == null
              ? <String, dynamic>{}
              : jsonDecode(raw) as Map<String, dynamic>;
          return CommonRoundedContainer(
            width: constraints.maxWidth,
            backgroundColor: colors.card,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: CommonText(
                          user['userName'] as String? ?? '已登录',
                          color: colors.textPrimary,
                          type: .xlarge,
                          fontWeight: .w500,
                        ),
                      ),
                      TextButton(
                        onPressed: _loggingOut ? null : _logout,
                        style: TextButton.styleFrom(
                          foregroundColor: colors.blue,
                        ),
                        child: Text(_loggingOut ? '正在登出…' : '登出'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  CommonText(
                    user['email'] as String? ?? '',
                    color: colors.textSecondary,
                    type: .medium,
                  ),
                ],
              ),
            ),
          );
        } else {
          return SizedBox(
            width: constraints.maxWidth,
            child: Column(
              crossAxisAlignment: .start,
              children: [
                CommonText(
                  "登录享有更多功能",
                  fontWeight: .w500,
                  color: colors.textPrimary,
                  type: .large,
                ),
                SizedBox(height: 10),
                CommonOpacityButton(
                  onPress: () => CommonNavigatorService.instance.present(
                    const LoginPage(),
                  ),
                  child: CommonRoundedContainer(
                    width: .infinity,
                    height: 50,
                    cornerRadius: 50 / 2,
                    backgroundColor: colors.blue,
                    alignment: .center,
                    child: CommonText(
                      "登录/注册",
                      color: Colors.white,
                      fontWeight: .w500,
                      type: .large,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
      },
    );
  }
}
