import 'dart:math';
import '../../../model/enum_collections/app_tab_navigator.dart';
import '../../../model/riverpods/app_config.dart';
import '../../../utils/colors.dart';
import '../../../utils/sizes.dart';
import '../common/common_rounded_container.dart';

import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

class CommonBottomNavigator extends ConsumerStatefulWidget {
  const CommonBottomNavigator({
    super.key,
    required this.selectedTab,
    required this.onChanged,
    this.onSearchSubmitted,
  });

  final AppTabNavigatorType selectedTab;
  final ValueChanged<AppTabNavigatorType> onChanged;
  final ValueChanged<String>? onSearchSubmitted;

  @override
  ConsumerState<CommonBottomNavigator> createState() =>
      _CommonBottomNavigatorState();
}

class _CommonBottomNavigatorState extends ConsumerState<CommonBottomNavigator> {
  static const _indicatorPadding = 5.0;
  static const _itemAnimationDuration = Duration(milliseconds: 280);
  static const _searchAnimationDuration = Duration(milliseconds: 360);
  static const _searchModeHeight = 48.0;
  static const _itemGap = 10.0;

  final _mainTabsKey = GlobalKey();
  final _tabKeys = <AppTabNavigatorType, GlobalKey>{
    AppTabNavigatorType.home: GlobalKey(),
    AppTabNavigatorType.favorite: GlobalKey(),
    AppTabNavigatorType.mine: GlobalKey(),
  };
  final _iconKeys = <AppTabNavigatorType, GlobalKey>{
    AppTabNavigatorType.home: GlobalKey(),
    AppTabNavigatorType.favorite: GlobalKey(),
    AppTabNavigatorType.mine: GlobalKey(),
  };
  final _iconWidths = <AppTabNavigatorType, double>{};
  final _tabWidths = <AppTabNavigatorType, double>{};
  final _searchFocusNode = FocusNode();

  AppTabNavigatorType _tabBeforeSearch = AppTabNavigatorType.home;
  double _mainTabsWidth = 276;
  double _indicatorLeft = _indicatorPadding;
  double _indicatorWidth = 120;
  bool _indicatorReady = false;

  bool get _isSearchMode => widget.selectedTab == AppTabNavigatorType.search;

  @override
  void initState() {
    super.initState();
    if (widget.selectedTab != AppTabNavigatorType.search) {
      _tabBeforeSearch = widget.selectedTab;
    }
  }

  @override
  void didUpdateWidget(covariant CommonBottomNavigator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedTab == AppTabNavigatorType.search &&
        oldWidget.selectedTab != AppTabNavigatorType.search) {
      _tabBeforeSearch = oldWidget.selectedTab;
    } else if (widget.selectedTab != AppTabNavigatorType.search) {
      _tabBeforeSearch = widget.selectedTab;
      _searchFocusNode.unfocus();
    }
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _scheduleMeasurements({
    AppTabNavigatorType? tab,
    bool markIndicatorReady = false,
  }) {
    final targetTab = tab ?? widget.selectedTab;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final rowBox =
          _mainTabsKey.currentContext?.findRenderObject() as RenderBox?;
      final tabBox =
          _tabKeys[targetTab]?.currentContext?.findRenderObject() as RenderBox?;
      final iconBox =
          _iconKeys[targetTab]?.currentContext?.findRenderObject()
              as RenderBox?;

      var needsUpdate = false;
      var nextMainTabsWidth = _mainTabsWidth;
      var nextIndicatorLeft = _indicatorLeft;
      var nextIndicatorWidth = _indicatorWidth;
      var nextIndicatorReady = _indicatorReady;

      if (tabBox != null &&
          (_tabWidths[targetTab] == null ||
              (tabBox.size.width - _tabWidths[targetTab]!).abs() >= 0.1)) {
        _tabWidths[targetTab] = tabBox.size.width;
        needsUpdate = true;
      }

      if (_tabWidths.length == _tabKeys.length) {
        final measuredMainTabsWidth = _tabWidths.values.fold<double>(
          0,
          (total, width) => total + width,
        );
        if ((measuredMainTabsWidth - _mainTabsWidth).abs() >= 0.1) {
          nextMainTabsWidth = measuredMainTabsWidth;
          needsUpdate = true;
        }
      }

      if (iconBox != null &&
          (_iconWidths[targetTab] == null ||
              (iconBox.size.width - _iconWidths[targetTab]!).abs() >= 0.1)) {
        _iconWidths[targetTab] = iconBox.size.width;
        needsUpdate = true;
      }

      // 指示器始终按当前选中 tab 定位：其它 tab 尺寸变化（如切换主题时首页 logo 换图）
      // 也会移动选中 tab 的位置，只在 targetTab == selectedTab 时更新会停在错误位置
      final selectedBox =
          _tabKeys[widget.selectedTab]?.currentContext?.findRenderObject()
              as RenderBox?;
      if (widget.selectedTab != AppTabNavigatorType.search &&
          rowBox != null &&
          selectedBox != null) {
        final tabOffset = selectedBox.localToGlobal(
          Offset.zero,
          ancestor: rowBox,
        );
        nextIndicatorLeft = tabOffset.dx + _indicatorPadding;
        nextIndicatorWidth = max(
          0.0,
          selectedBox.size.width - _indicatorPadding * 2,
        );
        nextIndicatorReady = _indicatorReady || markIndicatorReady;
        needsUpdate =
            needsUpdate ||
            (nextIndicatorLeft - _indicatorLeft).abs() >= 0.1 ||
            (nextIndicatorWidth - _indicatorWidth).abs() >= 0.1 ||
            nextIndicatorReady != _indicatorReady;
      }

      if (!needsUpdate) return;
      setState(() {
        _mainTabsWidth = nextMainTabsWidth;
        _indicatorLeft = nextIndicatorLeft;
        _indicatorWidth = nextIndicatorWidth;
        _indicatorReady = nextIndicatorReady;
      });
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _scheduleMeasurements();
      final sizes = AppSizes.of(context);
      final colors = AppColors.colorWithTheme(
        ref.watch(AppProvider.config).themeMode,
      );

      final barWidth = min(
        constraints.maxWidth,
        min(sizes.screenWidth, sizes.maxBottomBarWidth),
      );
      final compactTabWidth = _compactTabWidth;
      final availableWidth = max(
        compactTabWidth + _itemGap + _searchModeHeight,
        barWidth - 40,
      );
      final searchContentWidth = max(
        _searchModeHeight,
        availableWidth - compactTabWidth - _itemGap,
      );
      return SizedBox(
        width: barWidth,
        height: sizes.bottomNavigationBarHeight,
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _isSearchMode ? 1.0 : 0.0),
            duration: _searchAnimationDuration,
            curve: Curves.easeInOutCubic,
            builder: (context, progress, _) {
              // 共用一个进度计算两个宽度，避免独立隐式动画在中间帧超出总宽。
              final normalMainWidth = min(
                _mainTabsWidth,
                barWidth - _itemGap - sizes.bottomNavigationBarHeight,
              );
              final mainWidth =
                  normalMainWidth +
                  (compactTabWidth - normalMainWidth) * progress;
              final currentSearchWidth =
                  sizes.bottomNavigationBarHeight +
                  (searchContentWidth - sizes.bottomNavigationBarHeight) *
                      progress;
              final height =
                  sizes.bottomNavigationBarHeight +
                  (_searchModeHeight - sizes.bottomNavigationBarHeight) *
                      progress;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: mainWidth,
                    height: height,
                    child: _mainTabsContainer(
                      colors,
                      sizes,
                      compactWidth: compactTabWidth,
                    ),
                  ),
                  const SizedBox(width: _itemGap),
                  SizedBox(
                    width: currentSearchWidth,
                    height: height,
                    child: _searchContainer(
                      colors,
                      sizes,
                      width: currentSearchWidth,
                      contentWidth: searchContentWidth,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
    },
  );

  Widget _mainTabsContainer(
    AppColors colors,
    AppSizes sizes, {
    required double compactWidth,
  }) {
    final height = _isSearchMode
        ? _searchModeHeight
        : sizes.bottomNavigationBarHeight;

    return AnimatedContainer(
      key: const ValueKey('main-tabs-container'),
      duration: _searchAnimationDuration,
      curve: Curves.easeInOutCubic,
      width: _isSearchMode ? compactWidth : _mainTabsWidth,
      height: height,
      clipBehavior: Clip.hardEdge,
      decoration: _glassDecoration(colors),
      child: LiquidGlassLens(
        style: LiquidGlassStyle(
          shape: LiquidGlassShape.squircle(borderWidth: 0),
          appearance: LiquidGlassAppearance(
            blur: LiquidGlassBlur(sigmaX: 5, sigmaY: 5),
          ),
        ),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned.fill(
              child: AnimatedOpacity(
                duration: _searchAnimationDuration,
                opacity: _isSearchMode ? 0 : 1,
                child: IgnorePointer(
                  ignoring: _isSearchMode,
                  child: OverflowBox(
                    alignment: Alignment.centerLeft,
                    minWidth: _mainTabsWidth,
                    maxWidth: _mainTabsWidth,
                    minHeight: sizes.bottomNavigationBarHeight,
                    maxHeight: sizes.bottomNavigationBarHeight,
                    child: _normalTabs(colors, sizes),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: AnimatedOpacity(
                duration: _searchAnimationDuration,
                opacity: _isSearchMode ? 1 : 0,
                child: IgnorePointer(
                  ignoring: !_isSearchMode,
                  child: GestureDetector(
                    key: const ValueKey('compact-tab-button'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _exitSearchMode,
                    child: Center(
                      child: Icon(
                        _getAppNavigatorIcon(type: _tabBeforeSearch),
                        color: colors.textPrimary,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _normalTabs(AppColors colors, AppSizes sizes) {
    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        AnimatedPositioned(
          duration: _itemAnimationDuration,
          curve: Curves.easeInOutCubic,
          left: _indicatorLeft,
          width: _indicatorWidth,
          top: _indicatorPadding,
          bottom: _indicatorPadding,
          child: AnimatedOpacity(
            duration: _itemAnimationDuration,
            opacity: _indicatorReady ? 1 : 0,
            child: CommonRoundedContainer(
              cornerRadius: 50,
              backgroundColor: colors.textPrimary.withAlpha(50),
            ),
          ),
        ),
        Row(
          key: _mainTabsKey,
          mainAxisSize: MainAxisSize.min,
          children: [
            _homeTabItem(sizes),
            _commonTabItem(colors, sizes, type: AppTabNavigatorType.favorite),
            _commonTabItem(colors, sizes, type: AppTabNavigatorType.mine),
          ],
        ),
      ],
    );
  }

  Widget _searchContainer(
    AppColors colors,
    AppSizes sizes, {
    required double width,
    required double contentWidth,
  }) {
    final height = _isSearchMode
        ? _searchModeHeight
        : sizes.bottomNavigationBarHeight;

    return AnimatedContainer(
      key: const ValueKey('search-container'),
      duration: _searchAnimationDuration,
      curve: Curves.easeInOutCubic,
      width: width,
      height: height,
      clipBehavior: Clip.hardEdge,
      decoration: _glassDecoration(colors),
      child: LiquidGlassLens(
        style: LiquidGlassStyle(
          shape: LiquidGlassShape.squircle(borderWidth: 0),
          appearance: LiquidGlassAppearance(
            blur: LiquidGlassBlur(sigmaX: 5, sigmaY: 5),
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedOpacity(
                duration: _searchAnimationDuration,
                opacity: _isSearchMode ? 0 : 1,
                child: IgnorePointer(
                  ignoring: _isSearchMode,
                  child: GestureDetector(
                    key: const ValueKey('search-button'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _enterSearchMode,
                    child: Center(child: _searchIcon(colors)),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: AnimatedOpacity(
                duration: _searchAnimationDuration,
                opacity: _isSearchMode ? 1 : 0,
                child: IgnorePointer(
                  ignoring: !_isSearchMode,
                  child: OverflowBox(
                    alignment: Alignment.centerLeft,
                    minWidth: contentWidth,
                    maxWidth: contentWidth,
                    minHeight: _searchModeHeight,
                    maxHeight: _searchModeHeight,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 15, right: 12),
                      child: Row(
                        children: [
                          _searchIcon(colors),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              focusNode: _searchFocusNode,
                              onSubmitted: widget.onSearchSubmitted,
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontFamily: 'MiSansVF',
                                fontSize: 16,
                              ),
                              cursorColor: colors.textPrimary,
                              decoration: InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                hintText: 'Search',
                                hintStyle: TextStyle(
                                  color: colors.textSecondary,
                                  fontFamily: 'MiSansVF',
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  ShapeDecoration _glassDecoration(AppColors colors) {
    return ShapeDecoration(
      color: colors.background.withAlpha(50),
      shape: SmoothRectangleBorder(
        borderRadius: SmoothBorderRadius(cornerRadius: 50, cornerSmoothing: 1),
        side: BorderSide(color: colors.textPrimary.withAlpha(50), width: 1),
      ),
    );
  }

  Widget _commonTabItem(
    AppColors colors,
    AppSizes sizes, {
    required AppTabNavigatorType type,
  }) {
    _scheduleMeasurements(tab: type, markIndicatorReady: true);
    return Semantics(
      label: type.name,
      selected: widget.selectedTab == type,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onChanged(type),
        child: SizedBox(
          key: _tabKeys[type],
          width: 76,
          height: sizes.bottomNavigationBarHeight,
          child: Center(
            child: Icon(
              _getAppNavigatorIcon(type: type),
              key: _iconKeys[type],
              color: colors.textPrimary,
              size: 28,
            ),
          ),
        ),
      ),
    );
  }

  Widget _homeTabItem(AppSizes sizes) => _commonTabItem(
    AppColors.colorWithTheme(ref.watch(AppProvider.themeMode)),
    sizes,
    type: AppTabNavigatorType.home,
  );

  Widget _searchIcon(AppColors colors) =>
      Icon(Icons.search_rounded, color: colors.textPrimary, size: 28);

  double get _compactTabWidth => _searchModeHeight;

  void _enterSearchMode() {
    if (!_isSearchMode) _tabBeforeSearch = widget.selectedTab;
    widget.onChanged(AppTabNavigatorType.search);
  }

  void _exitSearchMode() {
    _searchFocusNode.unfocus();
    widget.onChanged(_tabBeforeSearch);
  }

  IconData _getAppNavigatorIcon({required AppTabNavigatorType type}) =>
      switch (type) {
        AppTabNavigatorType.home => Icons.home_outlined,
        AppTabNavigatorType.favorite => Icons.favorite_border_rounded,
        AppTabNavigatorType.mine => Icons.person_outline_rounded,
        AppTabNavigatorType.search => Icons.search_rounded,
      };
}
