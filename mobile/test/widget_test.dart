import 'package:finadvisor/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the demo overview and its privacy warning', (
    tester,
  ) async {
    await tester.pumpWidget(const FinAdvisorApp());
    expect(
      find.text('Fictional data only. This is not a secure app.'),
      findsOneWidget,
    );
    expect(find.text('₹28,450.00'), findsOneWidget);
    expect(find.text('The Coffee House'), findsOneWidget);
  });

  testWidgets('navigates between the demo screens', (tester) async {
    await tester.pumpWidget(const FinAdvisorApp());
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    expect(find.text('Your transactions'), findsOneWidget);
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    expect(find.text('Your spending plan'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Demo profile'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Good morning, Alex'), findsOneWidget);
  });
}
