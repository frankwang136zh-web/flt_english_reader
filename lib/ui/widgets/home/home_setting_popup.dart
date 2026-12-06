import 'package:flutter_english_reader/services/app_event_bus.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_opacity_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_english_reader/model/reiverpod/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomeSettingPopup extends ConsumerStatefulWidget {
  const HomeSettingPopup({super.key, this.onConfirmed});

  final ValueChanged<String>? onConfirmed;

  @override
  ConsumerState<HomeSettingPopup> createState() => _HomeSettingPopupState();
}

class _HomeSettingPopupState extends ConsumerState<HomeSettingPopup> {
  static const _levels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
  late int _selectedLevel;

  @override
  void initState() {
    super.initState();
    _selectedLevel = _levels.indexOf(
      CommonStorage.getInstance().currentArticleLevel(),
    );
  }

  void _onConfirm() {
    final level = _levels[_selectedLevel];
    CommonStorage.getInstance().setCurrentArticleLevel(level);
    appEventBus.fire(ArticleLevelChangedEvent(level));
    Navigator.of(context).pop(level);
    widget.onConfirmed?.call(level);
  }

  @override
  Widget build(BuildContext context) {
    AppColors colors = AppColors.colorWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    final levelColor = switch (_selectedLevel) {
      0 || 1 => colors.green,
      2 || 3 => colors.orange,
      _ => colors.red,
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          // padding: .symmetric(horizontal: 25),
          color: colors.card,
          child: Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: SizedBox(height: 45)),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: .symmetric(horizontal: 20),
                        child: Row(
                          children: [
                            CommonText(
                              '文章难度',
                              color: colors.textPrimary,
                              type: .xlarge,
                              fontWeight: .w500,
                            ),
                            Spacer(),
                          ],
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Column(
                        mainAxisAlignment: .start,
                        crossAxisAlignment: .start,
                        children: [
                          Slider(
                            value: _selectedLevel.toDouble(),
                            min: 0,
                            max: (_levels.length - 1).toDouble(),
                            divisions: _levels.length - 1,
                            activeColor: levelColor,
                            onChanged: (value) {
                              HapticFeedback.lightImpact();
                              setState(() => _selectedLevel = value.round());
                            },
                          ),
                          Padding(
                            padding: .symmetric(horizontal: 20),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: List.generate(_levels.length, (index) {
                                final selected = index == _selectedLevel;
                                return CommonText(
                                  _levels[index],
                                  color: selected
                                      ? levelColor
                                      : colors.textSecondary,
                                  fontWeight: selected ? .w500 : .w400,
                                  type: .large,
                                );
                              }),
                            ),
                          ),
                          Padding(
                            padding: .only(left: 20, right: 20, top: 20),
                            child: CommonText(
                              '* 按 CEFR（欧洲语言共同参考框架） 英语等级划分，从 A1 入门到 C2 精通，选择适合你的阅读难度。',
                              fontWeight: .w400,
                              color: colors.textSecondary,
                              type: .medium,
                              maxLines: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  bottom: AppSizes.of(context).safeBottom + 10,
                  top: 10,
                ),
                child: CommonOpacityButton(
                  onPress: _onConfirm,
                  child: Container(
                    height: 50,
                    width: AppSizes.of(context).screenWidth - 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: levelColor,
                      borderRadius: BorderRadius.circular(25),
                    ),
                    child: CommonText(
                      '确认',
                      color: Colors.white,
                      type: .large,
                      fontWeight: .w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
