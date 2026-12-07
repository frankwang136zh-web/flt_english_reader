import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_english_reader/services/common_navigator_service.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_popup_view.dart';

void main() {
  testWidgets('sheet fills its panel and dismisses through mask and service', (
    tester,
  ) async {
    final navigator = CommonNavigatorService.instance;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator.navigatorKey,
        navigatorObservers: [navigator.observer],
        home: const Scaffold(),
      ),
    );
    CommonPopupView.present(
      const ColoredBox(key: ValueKey('content'), color: Colors.red),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('content'))),
      const Size(800, 200),
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('content')), findsNothing);
    final result = CommonPopupView.present<String>(const Text('Popup'));
    await tester.pumpAndSettle();
    navigator.popup('closed');
    await tester.pumpAndSettle();
    expect(await result, 'closed');
    expect(find.text('Popup'), findsNothing);
    CommonPopupView.present(const ColoredBox(color: Colors.blue));
    await tester.pumpAndSettle();
    final handle = find.byKey(const ValueKey('popup-drag-indicator'));
    expect(tester.getSize(handle), const Size(25, 5));
    await tester.timedDrag(
      handle,
      const Offset(0, 20),
      const Duration(milliseconds: 500),
    );
    await tester.pumpAndSettle();
    expect(handle, findsOneWidget);
    await tester.drag(handle, const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(handle, findsNothing);
  });
}
