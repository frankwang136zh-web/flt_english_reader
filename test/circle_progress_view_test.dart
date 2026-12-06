import 'package:flutter/material.dart';
import 'package:flutter_english_reader/ui/widgets/common/circle_progress_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'scroll-style updates repaint immediately without rebuilding parent',
    (tester) async {
      final controller = CircleProgressController();
      addTearDown(controller.dispose);
      var builds = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              builds++;
              return Center(
                child: CircleProgressView(
                  controller: controller,
                  duration: Duration.zero,
                ),
              );
            },
          ),
        ),
      );
      final element = tester.element(find.byType(CustomPaint).last);
      controller.updateProgress(0.3);
      await tester.pump();
      controller.updateProgress(0.8);
      await tester.pump();
      expect(controller.progress, 0.8);
      expect(builds, 1);
      expect(element, same(tester.element(find.byType(CustomPaint).last)));
      await tester.pumpWidget(const SizedBox());
      controller.updateProgress(1);
      expect(tester.takeException(), isNull);
    },
  );
}
