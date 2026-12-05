import 'package:flutter/widgets.dart';

enum AppFontSize {
  small(scaleFactor: 0.9, storageKey: 'small'),
  standard(scaleFactor: 1, storageKey: 'standard'),
  large(scaleFactor: 1.15, storageKey: 'large'),
  extraLarge(scaleFactor: 1.3, storageKey: 'extra_large');

  const AppFontSize({required this.scaleFactor, required this.storageKey});

  final double scaleFactor;
  final String storageKey;

  TextScaler get textScaler => TextScaler.linear(scaleFactor);

  static AppFontSize fromStorage(String? value) {
    return values.firstWhere(
      (size) => size.storageKey == value,
      orElse: () => standard,
    );
  }

  static AppFontSize closestTo(TextScaler textScaler) {
    const referenceFontSize = 16.0;
    final systemSize = textScaler.scale(referenceFontSize);

    return values.reduce((closest, candidate) {
      final closestDistance =
          (closest.textScaler.scale(referenceFontSize) - systemSize).abs();
      final candidateDistance =
          (candidate.textScaler.scale(referenceFontSize) - systemSize).abs();
      return candidateDistance < closestDistance ? candidate : closest;
    });
  }
}
