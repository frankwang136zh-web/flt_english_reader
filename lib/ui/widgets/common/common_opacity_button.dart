import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/utils/haptics.dart';

class CommonOpacityButton extends StatefulWidget {
  const CommonOpacityButton({
    super.key,
    this.onPress,
    required this.child,
    this.active = true,
    this.inactiveOpacity = 0.3,
    this.isOpacityEffect = true,
  });

  final VoidCallback? onPress;
  final Widget child;
  final bool active;
  final double inactiveOpacity;
  final bool isOpacityEffect;
  @override
  State<CommonOpacityButton> createState() => _CommonOpacityButtonState();
}

class _CommonOpacityButtonState extends State<CommonOpacityButton>
    with SingleTickerProviderStateMixin {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return widget.active
        ? widget.isOpacityEffect
              ? CupertinoButton(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.all(0),
                  onPressed: () {
                    Haptics.lightImpact();
                    widget.onPress?.call();
                  },
                  color: Colors.transparent,
                  child: widget.child,
                )
              : GestureDetector(
                  onTap: () {
                    Haptics.lightImpact();
                    widget.onPress?.call();
                  },
                  child: widget.child,
                )
        : Opacity(opacity: widget.inactiveOpacity, child: widget.child);
  }
}
