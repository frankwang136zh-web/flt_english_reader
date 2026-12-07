import 'package:flutter/material.dart';
import 'package:flutter_english_reader/utils/article_settings_storage.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/services/common_navigator_service.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

class ArticleSettingPopup extends ConsumerStatefulWidget {
  const ArticleSettingPopup({super.key});

  @override
  ConsumerState<ArticleSettingPopup> createState() =>
      _ArticleSettingPopupState();
}

class _ArticleSettingPopupState extends ConsumerState<ArticleSettingPopup> {
  static const _fonts = ['小', '默认', '大', '超大'];
  static const _spacing = ['1.0', '1.2', '1.5', '2.0'];
  ArticleSettings get _settings => ref.read(articleSettingsProvider);

  Future<void> _update({
    int? fontSizeIndex,
    int? lineHeightIndex,
    bool? eyeProtection,
  }) async {
    final next = ArticleSettings(
      fontSizeIndex: fontSizeIndex ?? _settings.fontSizeIndex,
      lineHeightIndex: lineHeightIndex ?? _settings.lineHeightIndex,
      eyeProtection: eyeProtection ?? _settings.eyeProtection,
    );
    ref.read(articleSettingsProvider.notifier).state = next;
    try {
      await ArticleSettingsStorage.save(next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('保存失败，请重试')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors colors = AppColors.colorWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    ref.watch(articleSettingsProvider);
    AppSizes sizes = AppSizes.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          // padding: .symmetric(horizontal: 20),
          padding: .only(
            left: sizes.pageHorizontalPadding,
            right: sizes.pageHorizontalPadding,
            top: 40,
          ),
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: Row(
                  spacing: 20,
                  children: [
                    CommonText(
                      '设置',
                      type: .xxlarge,
                      color: colors.textPrimary,
                      fontWeight: .w500,
                    ),
                    Spacer(),
                    CommonScaleButton(
                      onPress: () => CommonNavigatorService.instance.pop(),
                      child: Icon(
                        Icons.close_rounded,
                        color: colors.textPrimary,
                        fontWeight: .w600,
                        size: 28,
                      ),
                    ),
                    // Expanded(
                    //   child: ,
                    // ),

                    // IconButton(
                    //   tooltip: '关闭',
                    //   onPressed: () => Navigator.of(context).pop(),
                    //   icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                    // ),
                  ],
                ),
              ),
              Container(height: 1, color: colors.textPrimary.withAlpha(20)),
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: SizedBox(height: 10)),
                    SliverToBoxAdapter(child: _eyeProtectionModeView(colors)),
                    SliverToBoxAdapter(child: _fontSizeView(colors)),
                    SliverToBoxAdapter(child: _lineHeight(colors)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _eyeProtectionModeView(AppColors colors) {
    return SizedBox(
      height: 50,
      child: Row(
        children: [
          CommonText("护眼模式", color: colors.textPrimary, type: .large),
          Spacer(),
          LiquidGlassSwitch(
            value: _settings.eyeProtection,
            onChanged: (value) {
              _update(eyeProtection: value);
            },
          ),
        ],
      ),
    );
  }

  Widget _fontSizeView(AppColors colors) => _slider(
    colors,
    '字号',
    _fonts,
    _settings.fontSizeIndex,
    (value) => _update(fontSizeIndex: value),
  );

  Widget _lineHeight(AppColors colors) => _slider(
    colors,
    '行间距',
    _spacing,
    _settings.lineHeightIndex,
    (value) => _update(lineHeightIndex: value),
  );

  Widget _slider(
    AppColors colors,
    String title,
    List<String> labels,
    int selected,
    ValueChanged<int> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 15),
      child: Column(
        children: [
          Row(
            children: [
              CommonText(title, color: colors.textPrimary, type: .large),
              const Spacer(),
              CommonText(
                labels[selected],
                color: colors.textPrimary,
                type: .large,
              ),
            ],
          ),
          Slider(
            value: selected.toDouble(),
            min: 0,
            max: 3,
            divisions: 3,
            activeColor: colors.green,
            onChanged: (value) => onChanged(value.round()),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(
                labels.length,
                (index) => CommonText(
                  labels[index],
                  color: index == selected
                      ? colors.green
                      : colors.textSecondary,
                  fontWeight: index == selected ? .w500 : .w400,
                  type: .large,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
