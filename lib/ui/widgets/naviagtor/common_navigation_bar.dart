import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/services/common_navigator_service.dart';
import 'package:flutter_english_reader/ui/widgets/common/art_text.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_circle_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum NavigationBarBackType { close, back, none }

class CommonNavigationBar extends ConsumerStatefulWidget {
  final String? leadingTitle;
  final String? centerTitle;
  final Widget? tralingChild;
  final NavigationBarBackType backType;
  final bool isArtLeading;
  final VoidCallback? onPressedBackButton;
  const CommonNavigationBar({
    super.key,
    this.leadingTitle,
    this.onPressedBackButton,
    this.centerTitle,
    this.tralingChild,
    this.backType = .none,
    this.isArtLeading = false,
  });

  @override
  ConsumerState<CommonNavigationBar> createState() =>
      _CommonNavigationBarState();
}

class _CommonNavigationBarState extends ConsumerState<CommonNavigationBar> {
  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    AppColors colors = AppColors.colorWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    return SizedBox(
      width: sizes.screenWidth,
      height: sizes.navigationBarHeight + sizes.safeTop,
      child: Column(
        children: [
          Container(
            margin: .only(top: sizes.safeTop),
            padding: .symmetric(horizontal: sizes.pageHorizontalPadding),
            child: Stack(
              children: [
                Row(
                  children: [
                    widget.backType != .none
                        ? CommonCircleButton(
                            onPressed: () {
                              widget.onPressedBackButton?.call();
                              CommonNavigatorService.instance.pop();
                            },
                            child: Icon(
                              widget.backType == .close
                                  ? Icons.close
                                  : Icons.chevron_left_rounded,
                              color: colors.textPrimary,
                              fontWeight: .w500,
                              size: 32,
                            ),
                          )
                        : Container(),

                    widget.leadingTitle != null
                        ? widget.isArtLeading
                              ? ArtText(
                                  widget.leadingTitle ?? '',
                                  color: colors.textPrimary,
                                  fontWeight: .w600,
                                  type: .headline,
                                  enableTextScaling: false,
                                )
                              : CommonText(
                                  widget.leadingTitle ?? '',
                                  color: colors.textPrimary,
                                  fontWeight: .w600,
                                  type: .headline,
                                  enableTextScaling: false,
                                )
                        : Container(),
                    Spacer(),
                    widget.tralingChild ?? Container(),
                  ],
                ),
                Align(
                  child: widget.centerTitle != null
                      ? Container(
                          height: sizes.navigationBarHeight,
                          alignment: .center,
                          // padding: .only(top: sizes.safeTop),
                          child: CommonText(
                            widget.centerTitle ?? '',
                            color: colors.textPrimary,
                            fontWeight: .w500,
                            type: .xlarge,
                          ),
                        )
                      : Container(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
