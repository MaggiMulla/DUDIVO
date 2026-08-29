import 'package:flutter_test/flutter_test.dart';

import 'package:dudivo_app/app/app.dart';

void main() {
  testWidgets('DUDIVO app starts correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const DUDIVOApp());

    expect(find.text('DUDIVO'), findsOneWidget);
    expect(find.text('Discover'), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });
}
