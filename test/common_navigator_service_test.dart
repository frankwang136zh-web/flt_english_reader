import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_english_reader/services/common_navigator_service.dart';

void main() {
  testWidgets('bound service tracks navigation and returns results', (
    tester,
  ) async {
    final service = CommonNavigatorService.instance;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: service.navigatorKey,
        navigatorObservers: [service.observer],
        home: const Scaffold(body: Text('Root')),
      ),
    );
    expect(service.routeStack.length, 1);
    expect(service.pop(), isFalse);
    final result = service.push<String>(
      const Scaffold(body: Text('Detail')),
      routeName: '/detail',
    );
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsOneWidget);
    expect(service.currentRoute?.settings.name, '/detail');
    expect(service.routeStack.length, 2);
    expect(service.pop('done'), isTrue);
    await tester.pumpAndSettle();
    expect(await result, 'done');
    expect(service.routeStack.length, 1);
    expect(find.text('Root'), findsOneWidget);
  });
}
