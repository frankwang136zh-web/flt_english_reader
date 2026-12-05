import 'package:flutter/services.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';

abstract final class Haptics {
  static bool get _enabled => CommonStorage.getInstance().isHapticFeedback();

  static void lightImpact() {
    if (_enabled) HapticFeedback.lightImpact();
  }

  static void selectionClick() {
    if (_enabled) HapticFeedback.selectionClick();
  }
}
