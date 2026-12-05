import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/ui/pages/favorite/favorite_page.dart';
import 'package:flutter_english_reader/ui/pages/mine/mine_page.dart';
import 'package:flutter_english_reader/ui/pages/search/search_page.dart';
import '../model/enum_collections/app_tab_navigator.dart';
import 'widgets/naviagtor/common_bottom_navigator.dart';
import 'pages/today/home_page.dart';

class MainTabPage extends StatefulWidget {
  const MainTabPage({super.key});

  @override
  State<MainTabPage> createState() => _MainTabPageState();
}

class _MainTabPageState extends State<MainTabPage> {
  AppTabNavigatorType _selectedTab = AppTabNavigatorType.home;
  String _keyword = '';

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Stack(
        children: [
          IndexedStack(
            index: _selectedTab.index,
            children: [
              const HomePage(),
              FavoritePage(),
              MinePage(),
              SearchPage(),
            ],
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            left: 0,
            right: 0,
            bottom: keyboard + (keyboard > 0 ? 10 : max(safeBottom, 12)),
            child: Center(
              child: CommonBottomNavigator(
                selectedTab: _selectedTab,
                onChanged: (tab) => setState(() => _selectedTab = tab),
                onSearchSubmitted: (keyword) {
                  setState(() => _keyword = keyword.trim());
                  FocusScope.of(context).unfocus();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// class _TabPlaceholder extends StatelessWidget {
//   const _TabPlaceholder({required this.title, this.message});
//   final String title;
//   final String? message;

//   @override
//   Widget build(BuildContext context) => SafeArea(
//     child: Center(
//       child: Column(
//         mainAxisSize: MainAxisSize.min,
//         children: [
//           Text(title, style: Theme.of(context).textTheme.headlineMedium),
//           if (message != null) ...[const SizedBox(height: 12), Text(message!)],
//         ],
//       ),
//     ),
//   );
// }
