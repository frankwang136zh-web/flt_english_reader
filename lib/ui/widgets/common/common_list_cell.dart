import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_opacity_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/utils/colors.dart';

class CommonListCell extends ConsumerStatefulWidget {
  final String title;
  final Color? titleColor;
  final String? iconPath;
  final IconData? icon;
  final String? subTitle;
  final bool showAccIndicator;
  final double horizontalPadding;
  final double verticalPadding;
  final Widget? trailingChild;
  final VoidCallback? onPressed;
  final bool active;

  const CommonListCell({
    super.key,
    required this.title,
    this.titleColor,
    this.iconPath,
    this.icon,
    this.subTitle,
    this.showAccIndicator = true,
    this.horizontalPadding = 15,
    this.verticalPadding = 18,
    this.trailingChild,
    this.onPressed,
    this.active = true,
  });

  @override
  ConsumerState<CommonListCell> createState() => _CommonListCellState();
}

class _CommonListCellState extends ConsumerState<CommonListCell> {
  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    AppColors colors = AppColors(brightness);
    return LayoutBuilder(
      builder: (context, constraints) {
        return CommonOpacityButton(
          active: widget.active,
          inactiveOpacity: 1,
          onPress: () {
            widget.onPressed?.call();
          },
          child: Container(
            width: constraints.maxWidth,
            padding: .symmetric(
              horizontal: widget.horizontalPadding,
              vertical: widget.verticalPadding,
            ),
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Row(
                  children: [
                    if (widget.iconPath != null)
                      Image.asset(
                        widget.iconPath!,
                        width: 18,
                        fit: .fitWidth,
                        color: colors.textPrimary,
                      ),
                    if (widget.iconPath == null && widget.icon != null)
                      Icon(widget.icon, size: 18, color: colors.textPrimary),
                    Expanded(
                      child: Container(
                        margin: EdgeInsets.only(
                          left: widget.iconPath != null || widget.icon != null
                              ? 10
                              : 0,
                          right: 20,
                        ),
                        child: CommonText(
                          widget.title,
                          color: widget.titleColor ?? colors.textPrimary,
                          type: .large,
                          fontWeight: .normal,
                          maxLines: 2,
                          overflow: .ellipsis,
                        ),
                      ),
                    ),
                    widget.trailingChild ?? Container(),
                    if (widget.showAccIndicator)
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: colors.textPrimary.withAlpha(150),
                      ),
                  ],
                ),
                if (widget.subTitle != null)
                  Container(
                    margin: EdgeInsets.only(
                      left:
                          18 +
                          (widget.iconPath != null || widget.icon != null
                              ? 10
                              : 0),
                    ),
                    child: CommonText(
                      widget.subTitle!,
                      color: colors.textSecondary,
                      type: .medium,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
