import 'dart:convert';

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
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Your profile'), findsOneWidget);
    expect(find.text('Register local profile'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Good morning, Alex'), findsOneWidget);
  });

  test('accepts only reserved fictional profile contacts', () {
    expect(DemoProfile.validateEmail('alex@example.com'), isNull);
    expect(DemoProfile.validateEmail('alex@gmail.com'), isNotNull);
    expect(DemoProfile.validatePhone('0000000000'), isNull);
    expect(DemoProfile.validatePhone('1111111111'), isNull);
    expect(DemoProfile.validatePhone('9876543210'), isNotNull);
  });

  test('profile JSON round trips local contact data', () {
    const profile = DemoProfile(email: 'alex@example.com', phone: '0000000000');
    final restored = DemoProfile.fromJson(profile.toJson());
    expect(restored.email, profile.email);
    expect(restored.phone, profile.phone);
  });

  test('manual expenses convert decimal INR to exact paise', () {
    expect(DemoTransaction.parseAmountPaise('125.50'), 12550);
    expect(DemoTransaction.parseAmountPaise('1.5'), 150);
    expect(DemoTransaction.parseAmountPaise('1'), 100);
    expect(DemoTransaction.parseAmountPaise('0'), isNull);
    expect(DemoTransaction.parseAmountPaise('1000000.01'), isNull);
    expect(DemoTransaction.parseAmountPaise('12.345'), isNull);
  });

  test('manual expense JSON round trips exact paise and classification', () {
    const transaction = DemoTransaction(
      description: 'Fictional market',
      amountPaise: 12550,
      category: 'Groceries',
      priority: 'Need',
    );
    final restored = DemoTransaction.fromJson(transaction.toJson());
    expect(restored.description, transaction.description);
    expect(restored.amountPaise, 12550);
    expect(restored.category, 'Groceries');
    expect(restored.priority, 'Need');
  });

  test('CSV parser accepts exact header and paise values', () {
    final result = CsvImportParser.parse(
      utf8.encode(
        'date,description,amount\n'
        '2026-11-25,Green Market,1250.00\n'
        '2026-11-23,"Cafe, Example",125.50\n',
      ),
    );
    expect(result.errors, isEmpty);
    expect(result.rows, hasLength(2));
    expect(result.rows[0].amountPaise, 125000);
    expect(result.rows[1].description, 'Cafe, Example');
  });

  test('CSV parser rejects invalid rows and wrong header', () {
    final invalidRow = CsvImportParser.parse(
      utf8.encode('date,description,amount\n2026-02-30,Invalid,12.00\n'),
    );
    expect(invalidRow.errors, isNotEmpty);

    final wrongHeader = CsvImportParser.parse(
      utf8.encode('Date,Description,Amount\n'),
    );
    expect(wrongHeader.errors, isNotEmpty);
  });
}
