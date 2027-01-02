import 'dart:async';
import 'dart:convert';

import 'package:finadvisor/main.dart';
import 'package:finadvisor/input_methods.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() {
    _TestSecureStorage._values.clear();
    _TestSecureStorage.failingReadKey = null;
    _TestSecureStorage.failingWriteKey = null;
    _TestSecureStorage.failAfterWrite = false;
    _TestSecureStorage.blockedWriteKey = null;
    _TestSecureStorage.writeGate = null;
    _TestSecureStorage.failingDeleteKey = null;
  });

  testWidgets('category tiles use distinct subtle colors for new categories', (
    tester,
  ) async {
    const storage = _TestSecureStorage();
    final controller = MvpController(
      transactions: LocalTransactionRepository(storage: storage),
    );
    await controller.load();
    await controller.addCategory('Travel');
    await tester.pumpWidget(
      FinAdvisorApp(
        controller: controller,
        profileRepository: LocalProfileRepository(storage: storage),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    Future<Color> tileAccent(String category) async {
      final tile = find.byKey(ValueKey('category-plan-$category'));
      await tester.scrollUntilVisible(
        tile,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      return tester
          .widget<CircleAvatar>(
            find.descendant(of: tile, matching: find.byType(CircleAvatar)),
          )
          .backgroundColor!;
    }

    final accents = <Color>{
      await tileAccent('Groceries'),
      await tileAccent('Other'),
      await tileAccent('Travel'),
    };
    expect(accents, hasLength(3));
    final travelCard = tester.widget<Card>(
      find.byKey(const ValueKey('category-plan-Travel')),
    );
    expect(travelCard.color!.a, lessThan(0.2));
  });

  FinAdvisorApp testApp() {
    const storage = _TestSecureStorage();
    return FinAdvisorApp(
      controller: MvpController(
        transactions: LocalTransactionRepository(storage: storage),
      ),
      profileRepository: LocalProfileRepository(storage: storage),
    );
  }

  testWidgets('shows the demo overview and its privacy warning', (
    tester,
  ) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    expect(
      find.text('Fictional data only. Stored locally. No network sync.'),
      findsOneWidget,
    );
    expect(find.text('TrueNorthSpend'), findsOneWidget);
    expect(find.byIcon(Icons.explore_rounded), findsOneWidget);
    expect(find.text('₹0.00'), findsWidgets);
    expect(find.byKey(const ValueKey('analyze-spending')), findsOneWidget);
  });

  testWidgets('uses a black background with navy, blue, and white surfaces', (
    tester,
  ) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final theme = Theme.of(tester.element(find.text('Good morning')));
    expect(theme.colorScheme.primary, const Color(0xff2563eb));
    expect(theme.colorScheme.surface, const Color(0xff142d4e));
    expect(theme.colorScheme.onSurface, const Color(0xffffffff));
    expect(theme.colorScheme.secondary, const Color(0xff2563eb));
    expect(theme.colorScheme.tertiary, const Color(0xffffffff));
    expect(theme.scaffoldBackgroundColor, const Color(0xff000000));
  });

  testWidgets('Home compares budget with expenses without showing income', (
    tester,
  ) async {
    const storage = _TestSecureStorage();
    final controller = MvpController(
      transactions: LocalTransactionRepository(storage: storage),
    );
    await tester.pumpWidget(
      FinAdvisorApp(
        controller: controller,
        profileRepository: LocalProfileRepository(storage: storage),
      ),
    );
    await tester.pumpAndSettle();
    final date = DateTime.now().toIso8601String().substring(0, 10);
    await controller.setBudget('Other', 18000);
    await controller.add(
      DemoTransaction(
        id: 'goal-income',
        description: 'Fictional monthly income',
        amountPaise: 20000,
        category: 'Other',
        priority: 'Unclassified',
        date: date,
        type: 'Income',
      ),
    );
    await controller.add(
      DemoTransaction(
        id: 'goal-expense',
        description: 'Fictional monthly expense',
        amountPaise: 17500,
        category: 'Other',
        priority: 'Need',
        date: date,
      ),
    );
    await tester.pumpAndSettle();
    final budgetStatus = find.byKey(const ValueKey('home-budget-status'));
    await tester.scrollUntilVisible(
      budgetStatus,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Approaching budget'), findsOneWidget);
    expect(find.text('Income minus expenses'), findsNothing);
    expect(find.text('₹5.00'), findsOneWidget);
    final status = tester.widget<Text>(budgetStatus);
    expect(status.style?.color, const Color(0xfffacc15));
    final progress = tester.widget<LinearProgressIndicator>(
      find.byKey(const ValueKey('home-budget-progress')),
    );
    expect(progress.color, const Color(0xfffacc15));
    expect(progress.value, 17500 / 18000);
  });

  testWidgets('navigates between the demo screens', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    expect(find.text('Your transactions'), findsOneWidget);
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    expect(find.text('Your spending plan'), findsOneWidget);
    await tester.tap(find.text('Compare'));
    await tester.pumpAndSettle();
    expect(find.text('Category comparison'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Your profile'), findsOneWidget);
    expect(find.text('Register locally'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Good morning'), findsOneWidget);
  });

  testWidgets('first-time guide walks through every tab and persists', (
    tester,
  ) async {
    const storage = _TestSecureStorage();
    await tester.pumpWidget(
      FinAdvisorApp(
        enableFirstTimeGuide: true,
        controller: MvpController(
          transactions: LocalTransactionRepository(storage: storage),
        ),
        profileRepository: LocalProfileRepository(storage: storage),
      ),
    );
    await tester.pumpAndSettle();
    for (final (step, tab) in [
      (1, 'Home'),
      (2, 'Activity'),
      (3, 'Compare'),
      (4, 'Plan'),
      (5, 'Profile'),
    ]) {
      expect(find.textContaining('$step of 5 · $tab'), findsOneWidget);
      if (step < 5) {
        await tester.tap(find.byKey(const ValueKey('next-user-guide')));
        await tester.pumpAndSettle();
      }
    }
    await tester.tap(find.byKey(const ValueKey('next-user-guide')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-time-user-guide')), findsNothing);
    expect(
      await LocalProfileRepository(storage: storage)
          .hasCompletedFirstTimeGuide(),
      isTrue,
    );
    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets('profile display name updates the Home greeting', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Register locally'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Taylor Demo');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Taylor Demo'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Good morning, Taylor Demo'), findsOneWidget);
  });

  testWidgets('Activity guidance collapses and transaction list expands', (
    tester,
  ) async {
    const storage = _TestSecureStorage();
    final controller = MvpController(
      transactions: LocalTransactionRepository(storage: storage),
    );
    await tester.pumpWidget(
      FinAdvisorApp(
        controller: controller,
        profileRepository: LocalProfileRepository(storage: storage),
      ),
    );
    await tester.pumpAndSettle();
    final date = DateTime.now().toIso8601String().substring(0, 10);
    for (var index = 1; index <= 7; index++) {
      await controller.add(
        DemoTransaction(
          id: 'list-$index',
          description: 'Transaction $index',
          amountPaise: index * 100,
          category: 'Other',
          priority: 'Unclassified',
          date: date,
        ),
      );
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    expect(find.text('Input and import guidance'), findsOneWidget);
    expect(find.text('Choose a local file.'), findsNothing);
    await tester.tap(find.text('Input and import guidance'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Choose a local file.'), findsOneWidget);
    expect(find.text('Transaction 2'), findsNothing);
    final expand = find.byKey(const ValueKey('toggle-transaction-list'));
    await tester.scrollUntilVisible(
      expand,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(expand);
    await tester.pumpAndSettle();
    expect(find.text('Transaction 2'), findsOneWidget);
    final collapse = find.text('Show first 5 transactions');
    await tester.scrollUntilVisible(
      collapse,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(collapse);
    await tester.pumpAndSettle();
    expect(find.text('Transaction 2'), findsNothing);
  });

  testWidgets(
    'Analyze shows expense priorities and local budget observations',
    (tester) async {
      const storage = _TestSecureStorage();
      final controller = MvpController(
        transactions: LocalTransactionRepository(storage: storage),
      );
      await tester.pumpWidget(
        FinAdvisorApp(
          controller: controller,
          profileRepository: LocalProfileRepository(storage: storage),
        ),
      );
      await tester.pumpAndSettle();
      final date = DateTime.now().toIso8601String().substring(0, 10);
      await controller.setBudget('Groceries', 5000);
      for (final (id, amount, priority, category) in [
        ('need', 6000, 'Need', 'Groceries'),
        ('want', 2500, 'Want', 'Dining'),
        ('unclassified', 1000, 'Unclassified', 'Other'),
      ]) {
        await controller.add(
          DemoTransaction(
            id: id,
            description: id,
            amountPaise: amount,
            category: category,
            priority: priority,
            date: date,
          ),
        );
      }
      await tester.pumpAndSettle();
      final analyze = find.byKey(const ValueKey('analyze-spending'));
      await tester.scrollUntilVisible(
        analyze,
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(analyze);
      await tester.pump();
      expect(find.byKey(const ValueKey('analysis-progress')), findsOneWidget);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('spending-analysis')),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const ValueKey('spending-analysis')), findsOneWidget);
      expect(find.textContaining('Groceries: ₹60.00 spent'), findsOneWidget);

      final chartTitle = find.text('Expense distribution by priority');
      await tester.scrollUntilVisible(
        chartTitle,
        350,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Need (necessity)'), findsOneWidget);
      expect(find.text('Want'), findsOneWidget);
      expect(find.text('Unclassified'), findsOneWidget);
      expect(find.textContaining('₹60.00 · 63%'), findsOneWidget);
    },
  );

  testWidgets('categories can be added and removed without deleting history', (
    tester,
  ) async {
    const storage = _TestSecureStorage();
    final controller = MvpController(
      transactions: LocalTransactionRepository(storage: storage),
    );
    await tester.pumpWidget(
      FinAdvisorApp(
        controller: controller,
        profileRepository: LocalProfileRepository(storage: storage),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('manage-categories')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Travel',
    );
    await tester.tap(find.byTooltip('Add category'));
    await tester.pumpAndSettle();
    expect(controller.categories, contains('Travel'));
    final archive = find.byKey(const ValueKey('archive-category-Travel'));
    final categoryScroll = find
        .descendant(
          of: find.byKey(const ValueKey('category-manager-list')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(archive, 120, scrollable: categoryScroll);
    await tester.tap(archive);
    await tester.pumpAndSettle();
    expect(controller.archivedCategories, contains('Travel'));
    final restore = find.byKey(const ValueKey('restore-category-Travel'));
    await tester.scrollUntilVisible(restore, 120, scrollable: categoryScroll);
    await tester.tap(restore);
    await tester.pumpAndSettle();
    expect(controller.categories, contains('Travel'));
    expect(controller.archivedCategories, isNot(contains('Travel')));
  });

  testWidgets('over-budget crossings send optional local alerts', (
    tester,
  ) async {
    const storage = _TestSecureStorage();
    const notificationChannel = MethodChannel(
      'truenorthspend/budget_notifications',
    );
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      notificationChannel,
      (call) async {
        calls.add(call.method);
        return true;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        notificationChannel,
        null,
      ),
    );
    final controller = MvpController(
      transactions: LocalTransactionRepository(storage: storage),
    );
    await tester.pumpWidget(
      FinAdvisorApp(
        controller: controller,
        profileRepository: LocalProfileRepository(storage: storage),
      ),
    );
    await tester.pumpAndSettle();
    await controller.setBudgetNotificationsEnabled(true);
    await controller.setBudget('Groceries', 5000);
    final date = DateTime.now().toIso8601String().substring(0, 10);
    await controller.add(
      DemoTransaction(
        id: 'over-budget',
        description: 'Fictional groceries',
        amountPaise: 6000,
        category: 'Groceries',
        priority: 'Need',
        date: date,
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, ['showOverBudgetAlert']);
  });

  test('accepts only reserved fictional profile contacts', () {
    expect(DemoProfile.validateEmail('alex@example.com'), isNull);
    expect(DemoProfile.validateEmail('alex@gmail.com'), isNotNull);
    expect(DemoProfile.validatePhone('0000000000'), isNull);
    expect(DemoProfile.validatePhone('1111111111'), isNull);
    expect(DemoProfile.validatePhone('9876543210'), isNotNull);
  });

  test('profile JSON round trips local name and contact data', () {
    const profile = DemoProfile(
      name: 'Alex Example',
      email: 'alex@example.com',
      phone: '0000000000',
    );
    final restored = DemoProfile.fromJson(profile.toJson());
    expect(restored.name, profile.name);
    expect(restored.email, profile.email);
    expect(restored.phone, profile.phone);
    expect(
      DemoProfile.fromJson({'email': profile.email, 'phone': profile.phone})
          .name,
      isEmpty,
    );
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
      id: 'test-1',
      description: 'Fictional market',
      amountPaise: 12550,
      category: 'Groceries',
      priority: 'Need',
      attachments: [
        DemoAttachment(
          id: '1487c160-3f36-4f4f-b56b-8964c0d480c3',
          kind: 'audio',
          name: 'Voice note',
        ),
      ],
    );
    final restored = DemoTransaction.fromJson(transaction.toJson());
    expect(restored.description, transaction.description);
    expect(restored.amountPaise, 12550);
    expect(restored.category, 'Groceries');
    expect(restored.priority, 'Need');
    expect(restored.attachments.single.kind, 'audio');
  });

  test('transaction account and transfer-link fields round trip safely', () {
    const transaction = DemoTransaction(
      id: 'upi-transfer',
      description: 'Fictional transfer',
      amountPaise: 25000,
      category: 'Other',
      priority: 'Unclassified',
      accountType: 'UPI',
      date: '2026-11-25',
      type: 'Transfer',
      transferDirection: 'Incoming',
      transferGroupId: 'transfer-test',
    );
    final restored = DemoTransaction.fromJson(transaction.toJson());
    expect(restored.accountType, 'UPI');
    expect(restored.transferDirection, 'Incoming');
    expect(restored.transferGroupId, 'transfer-test');

    final legacy = DemoTransaction.fromJson({
      'id': 'legacy',
      'description': 'Old record',
      'amountPaise': 100,
    });
    expect(legacy.accountType, 'Unassigned');
    expect(legacy.transferDirection, 'Unspecified');
    expect(legacy.transferGroupId, isNull);
  });

  test('import review requires Cash or UPI and transfer direction', () {
    final expense = CsvImportRow(
      date: '2026-11-25',
      description: 'Market',
      amountPaise: 100,
    );
    expect(expense.accountType, 'UPI');
    expect(expense.priority, 'Unclassified');
    expect(expense.type, 'Expense');
    expect(expense.hasCompleteReview, isTrue);
    expense.accountType = 'Unassigned';
    expect(expense.hasCompleteReview, isFalse);
    expense.accountType = 'Cash';
    expect(expense.hasCompleteReview, isTrue);

    final transfer = CsvImportRow(
      date: '2026-11-25',
      description: 'Own account transfer',
      amountPaise: 100,
      type: 'Transfer',
      accountType: 'UPI',
    );
    expect(transfer.hasCompleteReview, isFalse);
    transfer.transferDirection = 'Outgoing';
    expect(transfer.hasCompleteReview, isTrue);
  });

  test('voice and receipt suggestions remain reviewable', () {
    final voice = VoiceTransactionDraft.parse(
      'Spent ₹125.50 at Green Market on 2026-11-25',
    );
    expect(voice.description, 'Green Market');
    expect(voice.amount, '125.50');
    expect(voice.date, '2026-11-25');

    final receipt = ReceiptTransactionDraft.parse(
      'Green Market\nDate 2026-11-25\nGrand Total ₹125.50',
    );
    expect(receipt.description, 'Green Market');
    expect(receipt.amount, '125.50');
    expect(receipt.date, '2026-11-25');

    final invoice = ReceiptTransactionDraft.parse(
      'TAX INVOICE\nGreen Market\nDate: 25/11/2026\n'
      'Tomatoes ₹40.00\nOnions ₹30.00\nGrand Total ₹70.00',
    );
    expect(invoice.description, 'Green Market');
    expect(invoice.amount, '70.00');
    expect(invoice.date, '2026-11-25');

    final invalidDate = ReceiptTransactionDraft.parse(
      'Market\nDate: 31/02/2026\nTotal ₹70.00',
    );
    expect(invalidDate.date, isNull);
  });

  test(
    'voice parsing preserves description spacing and extracts spoken fields',
    () {
      final voice = VoiceTransactionDraft.parse(
        'I spent one hundred and twenty five rupees for Green Market yesterday',
        referenceDate: DateTime(2027, 1, 2),
      );

      expect(voice.description, 'Green Market');
      expect(voice.amount, '125');
      expect(voice.date, '2027-01-01');

      final digits = VoiceTransactionDraft.parse(
        'Paid 250 on Fresh Market today',
        referenceDate: DateTime(2027, 1, 2),
      );
      expect(digits.description, 'Fresh Market');
      expect(digits.amount, '250');
      expect(digits.date, '2027-01-02');

      final bareDecimal = VoiceTransactionDraft.parse('Cafe 125.50');
      expect(bareDecimal.description, 'Cafe');
      expect(bareDecimal.amount, '125.50');

      final namedDate = VoiceTransactionDraft.parse(
        'Paid INR 40 at Cafe on 1st of January 2027',
        referenceDate: DateTime(2027, 1, 2),
      );
      expect(namedDate.description, 'Cafe');
      expect(namedDate.amount, '40');
      expect(namedDate.date, '2027-01-01');

      final descriptionOnly = VoiceTransactionDraft.parse('FreshMarket');
      expect(descriptionOnly.description, 'Fresh Market');
    },
  );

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

  test('PDF statement parser requires fields and defaults optional values', () {
    final result = PdfStatementParser.parse(
      'Statement period 2026-11\n'
      '2026-11-25 | Green Market | INR 1,250.50 | Refund\n'
      '2026-11-24 Cafe 125.00\n'
      '02/01/2027 | Corner Shop | INR 50.00\n'
      '2026-11-23 Big Market 1,250.50\n',
    );

    expect(result.errors, isEmpty);
    expect(result.rows, hasLength(4));
    expect(result.rows.first.amountPaise, 125050);
    expect(result.rows.first.type, 'Refund');
    expect(result.rows.last.type, 'Expense');
    expect(result.rows[2].date, '2027-01-02');
    expect(result.rows.last.description, 'Big Market');
    expect(result.rows.last.amountPaise, 125050);
    expect(result.rows.last.category, 'Other');
    expect(result.rows.last.priority, 'Unclassified');
  });

  test(
    'PDF statement parser rejects the entire file when a row is invalid',
    () {
      final result = PdfStatementParser.parse(
        '2026-02-30 | Market | 12.00\n'
        '2026-11-25 | Missing amount\n'
        '2026-11-24 | | 0.00\n'
        '2026-11-23 | Salary | 50.00 | Income\n',
      );

      expect(result.rows, isEmpty);
      expect(
        result.errors,
        contains('PDF row 1: invalid date; use YYYY-MM-DD or DD/MM/YYYY'),
      );
      expect(
        result.errors,
        contains('PDF row 2: expected a description and positive INR amount'),
      );
      expect(result.errors, contains('PDF row 3: invalid description'));
      expect(
        result.errors,
        contains('PDF row 4: type must be Expense, Transfer, or Refund'),
      );
    },
  );

  test('PDF statement parser rejects invalid dates', () {
    final result = PdfStatementParser.parse(
      '2026-11-25 | Market | 12.00\n'
      '25/13/2026 | Cafe | 5.00\n',
    );

    expect(result.rows, isEmpty);
    expect(
      result.errors,
      contains('PDF row 2: invalid date; use YYYY-MM-DD or DD/MM/YYYY'),
    );
  });

  test('PDF statement parser rejects files without transaction rows', () {
    final result = PdfStatementParser.parse('Bank statement\nNo data found');

    expect(result.rows, isEmpty);
    expect(result.errors.single, contains('PDF has no transaction rows'));
  });

  test('PDF parser reads Google Pay payments and skips incoming credits', () {
    final result = PdfStatementParser.parse(
      'Transaction statement\n'
      'Date & time Transaction details Amount\n'
      '01 Dec, 2026\n'
      '08:45 AM\n'
      'Paid to Market One ₹1,250.50\n'
      'UPI reference number: 123456789012\n'
      'Paid by Sample Bank\n'
      '02 Dec, 2026 Top-up to UPI Lite ₹500.00\n'
      'UPI reference number: 123456789013\n'
      '03 Dec, 2026 Received from Example Person ₹800.00\n'
      'UPI reference number: 123456789014\n',
    );

    expect(result.errors, isEmpty);
    expect(result.rows, hasLength(2));
    expect(result.rows.first.date, '2026-12-01');
    expect(result.rows.first.description, 'Market One');
    expect(result.rows.first.amountPaise, 125050);
    expect(result.rows.first.type, 'Expense');
    expect(result.rows.last.description, 'UPI Lite top-up');
    expect(result.rows.last.amountPaise, 50000);
    expect(result.rows.last.type, 'Transfer');
    expect(result.rows.last.transferDirection, 'Outgoing');
    expect(result.warnings.single, contains('1 incoming credits were skipped'));
  });

  test('PDF parser reads ICICI table columns and excludes deposits', () {
    final header =
        '${'S No.'.padRight(10)}'
        '${'Transaction Date'.padRight(30)}'
        '${'Cheque Number'.padRight(15)}'
        '${'Transaction Remarks'.padRight(30)}'
        '${'Withdrawal Amount (INR)'.padRight(26)}'
        '${'Deposit Amount (INR)'.padRight(24)}'
        'Balance (INR)';
    String row(
      int number,
      String date, {
      String cheque = '',
      String? withdrawal,
      String? deposit,
      required String balance,
    }) {
      final prefix = '${number.toString().padRight(8)}$date';
      return '${prefix.padRight(55)}'
          '${cheque.padRight(30)}'
          '${(withdrawal ?? '').padLeft(26).padRight(26)}'
          '${(deposit ?? '').padLeft(24).padRight(24)}'
          '$balance';
    }

    final result = PdfStatementParser.parse(
      'Statement of Transactions in Account\n'
      '$header\n'
      '${row(1, '02.12.2026', cheque: '123456789012', withdrawal: '1,534.00', balance: '175,061.59')}\n'
      'Market One\n'
      'UPI/Market One/SAMPLE/123456789012\n'
      '${row(2, '03.12.2026', deposit: '27.00', balance: '175,088.59')}\n'
      'Payroll\n'
      '${row(3, '04.12.2026', withdrawal: '500.00', balance: '174,588.59')}\n'
      'UPI LITE top-up\n'
      '${row(4, '05.12.2026', withdrawal: '15,000.00', balance: '159,588.59')}\n'
      'Debit trxn\n'
      'To RD Ac no\n',
    );

    expect(result.errors, isEmpty);
    expect(result.rows, hasLength(3));
    expect(result.rows.first.date, '2026-12-02');
    expect(result.rows.first.description, 'Market One');
    expect(result.rows.first.amountPaise, 153400);
    expect(result.rows.first.type, 'Expense');
    expect(result.rows[1].description, 'UPI LITE top-up');
    expect(result.rows[1].amountPaise, 50000);
    expect(result.rows[1].type, 'Transfer');
    expect(result.rows.last.description, 'Recurring deposit transfer');
    expect(result.rows.last.amountPaise, 1500000);
    expect(result.rows.last.type, 'Transfer');
    expect(result.warnings.single, contains('1 deposits/credits were skipped'));
  });

  test('PDF statement parser accepts rows beyond the previous limit', () {
    final text = List.generate(
      1001,
      (index) => '2026-11-25 | Market $index | 1.00',
    ).join('\n');

    final result = PdfStatementParser.parse(text);

    expect(result.errors, isEmpty);
    expect(result.rows, hasLength(1001));
  });

  test('CSV parser maps reordered columns without relaxing row validation', () {
    final parsed = CsvImportParser.parse(
      utf8.encode(
        'Memo,Amount,Posted On,Reference\n'
        'Green Market,125.50,2026-11-25,fictional-1\n'
        'Invalid,12.00,2026-02-30,fictional-2\n',
      ),
    );
    expect(parsed.requiresColumnMapping, isTrue);
    final mapped = CsvImportParser.mapColumns(
      parsed,
      const CsvColumnMapping(date: 2, description: 0, amount: 1),
    );

    expect(mapped.rows, hasLength(1));
    expect(mapped.rows.single.date, '2026-11-25');
    expect(mapped.rows.single.description, 'Green Market');
    expect(mapped.rows.single.amountPaise, 12550);
    expect(mapped.errors, contains('Row 3: invalid date'));
  });

  test('CSV parser accepts expense transfer and refund, but not income', () {
    final parsed = CsvImportParser.parse(
      utf8.encode(
        'Date,Description,Amount,Type\n'
        '2026-11-25,Market,125.50,Expense\n'
        '2026-11-24,Own account transfer,500.00,Transfer\n'
        '2026-11-23,Returned item,12.00,Refund\n'
        '2026-11-22,Salary,1000.00,Income\n',
      ),
    );
    final mapped = CsvImportParser.mapColumns(
      parsed,
      const CsvColumnMapping(date: 0, description: 1, amount: 2, type: 3),
    );
    expect(mapped.rows.map((row) => row.type), [
      'Expense',
      'Transfer',
      'Refund',
    ]);
    expect(
      mapped.errors,
      contains('Row 5: transaction type must be Expense, Transfer, or Refund'),
    );
  });

  test('CSV column mapping requires distinct in-range columns', () {
    final parsed = CsvImportParser.parse(
      utf8.encode(
        'Memo,Amount,Posted On\n'
        'Green Market,125.50,2026-11-25\n',
      ),
    );

    final duplicateColumn = CsvImportParser.mapColumns(
      parsed,
      const CsvColumnMapping(date: 0, description: 0, amount: 1),
    );
    final outOfRange = CsvImportParser.mapColumns(
      parsed,
      const CsvColumnMapping(date: 3, description: 0, amount: 1),
    );
    expect(
      duplicateColumn.errors,
      contains('Map date, description, and amount to different columns'),
    );
    expect(
      outOfRange.errors,
      contains('Map date, description, and amount to different columns'),
    );
  });

  testWidgets('CSV mapping dialog suggests headers and confirms mapping', (
    tester,
  ) async {
    CsvColumnMapping? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selected = await showDialog<CsvColumnMapping>(
                  context: context,
                  builder: (_) => const CsvColumnMappingDialog(
                    headers: ['Description', 'Transaction Date', 'Amount'],
                  ),
                );
              },
              child: const Text('Open mapping'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open mapping'));
    await tester.pumpAndSettle();
    expect(find.text('Date column'), findsOneWidget);
    expect(find.text('Description column'), findsOneWidget);
    await tester.tap(find.text('Continue to review'));
    await tester.pumpAndSettle();
    expect(selected?.date, 1);
    expect(selected?.description, 0);
    expect(selected?.amount, 2);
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

    final unterminated = CsvImportParser.parse(
      utf8.encode('date,description,amount\n2026-11-25,"Green Market,125.50\n'),
    );
    expect(unterminated.errors, contains('Unterminated quoted CSV field'));
  });

  test(
    'CSV parser rejects malformed quotes and reports physical line numbers',
    () {
      for (final description in ['ab"cd', '"quoted"suffix']) {
        final result = CsvImportParser.parse(
          utf8.encode(
            'date,description,amount\n2026-11-25,$description,1.00\n',
          ),
        );
        expect(result.errors, contains('Malformed quoted CSV field'));
      }
      final result = CsvImportParser.parse(
        utf8.encode(
          'date,description,amount\n'
          '2026-11-25,"First\nSecond",1.00\n'
          'bad,Invalid,1.00\n',
        ),
      );
      expect(result.errors, contains('Row 4: invalid date'));
    },
  );

  test('CSV stream stops reading once the size limit is exceeded', () async {
    var chunksRead = 0;
    Stream<List<int>> chunks() async* {
      chunksRead++;
      yield List<int>.filled(CsvImportParser.maxBytes, 65);
      chunksRead++;
      yield [65];
      chunksRead++;
      yield [65];
    }

    final result = await CsvImportParser.parseStream(chunks());
    expect(result.errors, contains('File exceeds 10 MB'));
    expect(chunksRead, 2);
  });

  test('CSV parser accepts up to 25,000 rows and rejects additional rows', () {
    const header = 'date,description,amount\n';
    const row = '2026-11-25,Market,1.00\n';
    final atLimit = CsvImportParser.parse(
      utf8.encode('$header${List.filled(CsvImportParser.maxRows, row).join()}'),
    );
    expect(atLimit.errors, isEmpty);
    expect(atLimit.rows, hasLength(CsvImportParser.maxRows));

    final overLimit = CsvImportParser.parse(
      utf8.encode(
        '$header${List.filled(CsvImportParser.maxRows + 1, row).join()}',
      ),
    );
    expect(
      overLimit.errors,
      contains('File exceeds ${CsvImportParser.maxRows} transactions'),
    );
  });

  test('classification is deterministic and separate by concept', () {
    expect(MvpController.classifyCategory('Green Market'), 'Groceries');
    expect(MvpController.classifyCategory('Cafe, Example'), 'Dining');
    expect(MvpController.classifyPriority('Green Market'), 'Need');
    expect(MvpController.classifyPriority('Cafe, Example'), 'Want');
  });

  test('duplicate detection uses date description and exact paise', () async {
    final controller = MvpController(
      transactions: LocalTransactionRepository(
        storage: const _TestSecureStorage(),
      ),
    );
    await controller.load();
    await controller.add(
      DemoTransaction(
        id: 'existing',
        date: '2026-11-25',
        description: 'Green Market',
        amountPaise: 125000,
        category: 'Groceries',
        priority: 'Need',
        source: 'CSV',
      ),
    );
    final row = CsvImportRow(
      date: '2026-11-25',
      description: 'green market',
      amountPaise: 125000,
    );
    expect(controller.isDuplicate(row), isTrue);
  });

  test(
    'import review choices and repeated rows persist with distinct IDs',
    () async {
      final controller = MvpController(
        transactions: LocalTransactionRepository(
          storage: const _TestSecureStorage(),
        ),
      );
      await controller.load();
      final first = CsvImportRow(
        date: '2026-11-25',
        description: 'Green Market',
        amountPaise: 100,
      );
      final duplicate = CsvImportRow(
        date: '2026-11-25',
        description: 'green market',
        amountPaise: 100,
      );
      controller.prepareImport([first, duplicate]);
      expect(first.duplicate, isFalse);
      expect(duplicate.duplicate, isTrue);
      expect(duplicate.included, isFalse);
      first.category = 'Dining';
      first.priority = 'Want';
      duplicate.included = true;
      await controller.importRows([first, duplicate]);
      await controller.load();
      expect(controller.items, hasLength(2));
      expect(controller.items.first.category, 'Dining');
      expect(controller.items.first.priority, 'Want');
      expect(controller.items.map((item) => item.id).toSet(), hasLength(2));
    },
  );

  test(
    'CSV import persists expense, transfer, and refund types only',
    () async {
      final controller = MvpController(
        transactions: LocalTransactionRepository(
          storage: const _TestSecureStorage(),
        ),
      );
      await controller.load();
      await controller.importRows([
        CsvImportRow(
          date: '2026-11-25',
          description: 'Market',
          amountPaise: 100,
          accountType: 'Cash',
        ),
        CsvImportRow(
          date: '2026-11-24',
          description: 'Between own accounts',
          amountPaise: 200,
          type: 'Transfer',
          accountType: 'Cash',
          transferDirection: 'Outgoing',
        ),
        CsvImportRow(
          date: '2026-11-23',
          description: 'Returned item',
          amountPaise: 300,
          type: 'Refund',
          accountType: 'UPI',
        ),
      ]);
      await controller.load();
      expect(controller.items.map((item) => item.type), [
        'Expense',
        'Transfer',
        'Refund',
      ]);
      expect(controller.items.map((item) => item.accountType), [
        'Cash',
        'Cash',
        'UPI',
      ]);
      expect(controller.items[1].transferDirection, 'Outgoing');
      expect(controller.budgets, isEmpty);
      expect(controller.items.first.amountText, '− ₹1.00');
      expect(controller.items.last.amountText, '+ ₹3.00');
    },
  );

  test('PDF imports retain their source in transaction data', () async {
    final controller = MvpController(
      transactions: LocalTransactionRepository(
        storage: const _TestSecureStorage(),
      ),
    );
    await controller.load();
    await controller.importRows([
      CsvImportRow(date: '2026-11-25', description: 'Market', amountPaise: 100),
    ], source: 'PDF');

    expect(controller.items.single.source, 'PDF');
  });

  test(
    'CSV import provenance allows undo without removing manual edits',
    () async {
      final storage = const _TestSecureStorage();
      final controller = MvpController(
        transactions: LocalTransactionRepository(storage: storage),
      );
      await controller.load();
      await controller.add(
        const DemoTransaction(
          id: 'manual-1',
          description: 'Fictional manual entry',
          amountPaise: 500,
          category: 'Dining',
          priority: 'Want',
          date: '2026-11-25',
        ),
      );
      await controller.importRows([
        CsvImportRow(
          date: '2026-11-25',
          description: 'Fictional import',
          amountPaise: 12550,
          category: 'Groceries',
          priority: 'Need',
        ),
      ]);

      expect(controller.importIds, hasLength(1));
      final importId = controller.importIds.first;
      expect(controller.items.any((item) => item.importId == importId), isTrue);

      await controller.undoImport(importId);
      await controller.load();
      expect(controller.items, hasLength(1));
      expect(controller.items.single.id, 'manual-1');
      expect(controller.items.single.description, 'Fictional manual entry');
    },
  );

  test('Cash and UPI transfer rows link and persist as one route', () async {
    final controller = MvpController(
      transactions: LocalTransactionRepository(
        storage: const _TestSecureStorage(),
      ),
    );
    await controller.load();
    final outgoing = DemoTransaction(
      id: 'cash-out',
      description: 'Cash to UPI',
      amountPaise: 25000,
      category: 'Other',
      priority: 'Unclassified',
      accountType: 'Cash',
      date: '2026-11-25',
      type: 'Transfer',
      transferDirection: 'Outgoing',
    );
    final incoming = DemoTransaction(
      id: 'upi-in',
      description: 'Cash to UPI',
      amountPaise: 25000,
      category: 'Other',
      priority: 'Unclassified',
      accountType: 'UPI',
      date: '2026-11-25',
      type: 'Transfer',
      transferDirection: 'Incoming',
    );
    await controller.add(outgoing);
    await controller.add(incoming);
    final mismatched = DemoTransaction(
      id: 'upi-next-day',
      description: 'Cash to UPI',
      amountPaise: 25000,
      category: 'Other',
      priority: 'Unclassified',
      accountType: 'UPI',
      date: '2026-11-26',
      type: 'Transfer',
      transferDirection: 'Incoming',
    );
    await controller.add(mismatched);

    expect(controller.canLinkTransfers(outgoing, incoming), isTrue);
    expect(controller.canLinkTransfers(outgoing, mismatched), isFalse);
    await expectLater(
      controller.linkTransferRows(outgoing.id, mismatched.id),
      throwsArgumentError,
    );
    expect(controller.loaded, isTrue);
    expect(controller.writeFailed, isFalse);
    await controller.remove(mismatched.id);
    await controller.linkTransferRows(outgoing.id, incoming.id);
    expect(
      controller.transferRouteFor(controller.items.last),
      'Cash → UPI · Linked',
    );
    expect(controller.totalForType('Expense', month: DateTime(2026, 11)), 0);
    expect(controller.totalForType('Income', month: DateTime(2026, 11)), 0);
    await controller.load();
    expect(
      controller.items.every((item) => item.transferGroupId != null),
      isTrue,
    );
    expect(
      controller.items.first.transferGroupId,
      controller.items.last.transferGroupId,
    );

    await controller.remove('upi-in');
    expect(controller.items.single.transferGroupId, isNull);
  });

  test(
    'editing a linked transfer amount clears both sides of the link',
    () async {
      final controller = MvpController(
        transactions: LocalTransactionRepository(
          storage: const _TestSecureStorage(),
        ),
      );
      await controller.load();
      final outgoing = DemoTransaction(
        id: 'edit-cash-out',
        description: 'Cash to UPI',
        amountPaise: 25000,
        category: 'Other',
        priority: 'Unclassified',
        accountType: 'Cash',
        date: '2026-11-25',
        type: 'Transfer',
        transferDirection: 'Outgoing',
      );
      final incoming = DemoTransaction(
        id: 'edit-upi-in',
        description: 'Cash to UPI',
        amountPaise: 25000,
        category: 'Other',
        priority: 'Unclassified',
        accountType: 'UPI',
        date: '2026-11-25',
        type: 'Transfer',
        transferDirection: 'Incoming',
      );
      await controller.add(outgoing);
      await controller.add(incoming);
      await controller.linkTransferRows(outgoing.id, incoming.id);

      await controller.replace(
        controller.items.first.copyWith(amountPaise: 26000),
      );

      expect(
        controller.items.every((item) => item.transferGroupId == null),
        isTrue,
      );
      expect(
        controller.items.map(controller.transferRouteFor),
        everyElement(contains('Unlinked transfer')),
      );
    },
  );

  test(
    'undoing an imported transfer unlinks its retained manual match',
    () async {
      final controller = MvpController(
        transactions: LocalTransactionRepository(
          storage: const _TestSecureStorage(),
        ),
      );
      await controller.load();
      final outgoing = DemoTransaction(
        id: 'manual-cash-out',
        description: 'Cash to UPI',
        amountPaise: 25000,
        category: 'Other',
        priority: 'Unclassified',
        accountType: 'Cash',
        date: '2026-11-25',
        type: 'Transfer',
        transferDirection: 'Outgoing',
      );
      await controller.add(outgoing);
      await controller.importRows([
        CsvImportRow(
          date: '2026-11-25',
          description: 'Cash to UPI',
          amountPaise: 25000,
          type: 'Transfer',
          accountType: 'UPI',
          transferDirection: 'Incoming',
        ),
      ]);
      final importId = controller.items.first.importId!;
      final incoming = controller.items.first;
      await controller.linkTransferRows(outgoing.id, incoming.id);

      await controller.undoImport(importId);

      expect(controller.items, hasLength(1));
      expect(controller.items.single.id, outgoing.id);
      expect(controller.items.single.transferGroupId, isNull);
    },
  );

  testWidgets('Activity can link a reviewed Cash/UPI transfer pair', (
    tester,
  ) async {
    const storage = _TestSecureStorage();
    final controller = MvpController(
      transactions: LocalTransactionRepository(storage: storage),
    );
    await controller.load();
    await controller.add(
      const DemoTransaction(
        id: 'ui-cash-out',
        description: 'Cash transfer out',
        amountPaise: 5000,
        category: 'Other',
        priority: 'Unclassified',
        accountType: 'Cash',
        date: '2026-11-25',
        type: 'Transfer',
        transferDirection: 'Outgoing',
      ),
    );
    await controller.add(
      const DemoTransaction(
        id: 'ui-upi-in',
        description: 'UPI transfer in',
        amountPaise: 5000,
        category: 'Other',
        priority: 'Unclassified',
        accountType: 'UPI',
        date: '2026-11-25',
        type: 'Transfer',
        transferDirection: 'Incoming',
      ),
    );
    await tester.pumpWidget(
      FinAdvisorApp(
        controller: controller,
        profileRepository: LocalProfileRepository(storage: storage),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    expect(find.text('Your transactions'), findsOneWidget);
    expect(controller.items, hasLength(2));
    await tester.scrollUntilVisible(
      find.text('Cash transfer out'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('No matching transactions'), findsNothing);
    expect(find.text('Cash transfer out'), findsOneWidget);
    final cashRow = find.widgetWithText(ListTile, 'Cash transfer out');
    final linkButton = find.descendant(
      of: cashRow,
      matching: find.byTooltip('Link transfer rows'),
    );
    await tester.ensureVisible(linkButton);
    await tester.pumpAndSettle();
    await tester.tap(linkButton);
    await tester.pumpAndSettle();
    final transferOption = find.descendant(
      of: find.byType(SimpleDialog),
      matching: find.textContaining('UPI transfer in'),
    );
    expect(transferOption, findsOneWidget);
    await tester.ensureVisible(transferOption);
    await tester.tap(transferOption);
    await tester.pumpAndSettle();
    expect(find.textContaining('Cash → UPI · Linked'), findsNWidgets(2));
  });

  testWidgets('import review defaults values and shows amounts', (
    tester,
  ) async {
    final rows = [
      CsvImportRow(
        date: '2026-11-25',
        description: 'Cash expense',
        amountPaise: 1000,
      ),
      CsvImportRow(
        date: '2026-11-25',
        description: 'UPI transfer',
        amountPaise: 1000,
        type: 'Transfer',
      ),
    ];
    expect(rows.map((row) => row.accountType), everyElement('UPI'));
    expect(rows.map((row) => row.priority), everyElement('Unclassified'));
    expect(rows.first.type, 'Expense');
    List<CsvImportRow>? confirmed;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                confirmed = await showDialog<List<CsvImportRow>>(
                  context: context,
                  builder: (_) => CsvReviewDialog(
                    result: CsvParseResult(
                      rows: rows,
                      errors: const [],
                      warnings: const ['1 incoming credit was skipped.'],
                    ),
                  ),
                );
              },
              child: const Text('Open review'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open review'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Import notes:'), findsOneWidget);
    expect(
      find.textContaining('1 incoming credit was skipped.'),
      findsOneWidget,
    );
    expect(find.textContaining('₹10.00'), findsOneWidget);
    await tester.tap(find.text('Add selected'));
    await tester.pumpAndSettle();
    expect(
      find.text('Choose incoming or outgoing for each included transfer.'),
      findsOneWidget,
    );

    final reviewScrollable = find
        .descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Scrollable),
        )
        .first;
    final transferDirection = find.byKey(const ValueKey('import-direction-1'));
    await tester.scrollUntilVisible(
      transferDirection,
      120,
      scrollable: reviewScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(transferDirection);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Incoming').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add selected'));
    await tester.pumpAndSettle();
    expect(confirmed, hasLength(2));
    expect(confirmed!.first.accountType, 'UPI');
    expect(confirmed!.last.accountType, 'UPI');
    expect(confirmed!.first.priority, 'Unclassified');
    expect(confirmed!.last.transferDirection, 'Incoming');
  });

  testWidgets('PDF review corrects an OCR amount before import', (
    tester,
  ) async {
    final parsed = PdfStatementParser.parse(
      'Transaction statement\n'
      'UPI reference number\n'
      '02 Jan, 2027\n'
      'Paid to Khadija ₹75,000.00\n'
      'UPI reference number: 123456789012\n'
      '03 Jan, 2027 Top-up to UPI Lite ₹75,000.00\n'
      'UPI reference number: 123456789013\n',
    );
    expect(parsed.errors, isEmpty);
    expect(parsed.rows, hasLength(2));
    expect(parsed.rows.map((row) => row.amountPaise), everyElement(7500000));

    List<CsvImportRow>? imported;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                imported = await showDialog<List<CsvImportRow>>(
                  context: context,
                  builder: (_) => CsvReviewDialog(
                    result: parsed,
                    title: 'Review PDF import',
                  ),
                );
              },
              child: const Text('Open PDF review'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open PDF review'));
    await tester.pumpAndSettle();
    final reviewScrollable = find
        .descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Scrollable),
        )
        .first;
    for (var index = 0; index < 2; index++) {
      final amountField = find.byKey(ValueKey('import-amount-$index'));
      await tester.scrollUntilVisible(
        amountField,
        120,
        scrollable: reviewScrollable,
      );
      await tester.enterText(amountField, '7500.00');
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Add selected'));
    await tester.pumpAndSettle();
    expect(imported, hasLength(2));
    expect(imported!.map((row) => row.amountPaise), everyElement(750000));
  });

  test('budget spending is calculated by exact category paise', () async {
    final controller = MvpController(
      transactions: LocalTransactionRepository(
        storage: const _TestSecureStorage(),
      ),
    );
    await controller.load();
    await controller.add(
      const DemoTransaction(
        id: 'budget-1',
        description: 'Green Market',
        amountPaise: 12550,
        category: 'Groceries',
        priority: 'Need',
        date: '2026-11-25',
      ),
    );
    await controller.setBudget('Groceries', 10000);
    expect(
      controller.expenseForCategory('Groceries', month: DateTime(2026, 11)),
      12550,
    );
    expect(controller.budgets['Groceries'], 10000);
  });

  test(
    'category archive preserves history and custom categories persist',
    () async {
      const storage = _TestSecureStorage();
      final controller = MvpController(
        transactions: LocalTransactionRepository(storage: storage),
      );
      await controller.load();
      await controller.addCategory('Travel');
      await controller.setBudget('Travel', 10000);
      await controller.add(
        const DemoTransaction(
          id: 'travel-transaction',
          description: 'Fictional travel',
          amountPaise: 2500,
          category: 'Travel',
          priority: 'Want',
          date: '2026-11-25',
        ),
      );
      await controller.archiveCategory('Travel');
      expect(controller.categories.contains('Travel'), isFalse);
      expect(controller.archivedCategories, contains('Travel'));
      expect(controller.budgets['Travel'], 10000);
      expect(
        controller.expenseForCategory('Travel', month: DateTime(2026, 11)),
        2500,
      );

      final restored = MvpController(
        transactions: LocalTransactionRepository(storage: storage),
      );
      await restored.load();
      expect(restored.archivedCategories, contains('Travel'));
      expect(restored.items.single.category, 'Travel');
      await restored.restoreCategory('Travel');
      expect(restored.categories, contains('Travel'));
      expect(restored.archivedCategories, isEmpty);
      expect(restored.overBudgetCategories(month: DateTime(2026, 11)), isEmpty);
    },
  );

  test('budget notification preference persists and defaults off', () async {
    const storage = _TestSecureStorage();
    final controller = MvpController(
      transactions: LocalTransactionRepository(storage: storage),
    );
    await controller.load();
    expect(controller.budgetNotificationsEnabled, isFalse);
    await controller.setBudgetNotificationsEnabled(true);
    final restored = MvpController(
      transactions: LocalTransactionRepository(storage: storage),
    );
    await restored.load();
    expect(restored.budgetNotificationsEnabled, isTrue);
    await restored.setBudgetNotificationsEnabled(false);
    expect(restored.budgetNotificationsEnabled, isFalse);
  });

  test(
    'monthly savings goal persists and milestone titles follow recorded net',
    () async {
      final storage = const _TestSecureStorage();
      final controller = MvpController(
        transactions: LocalTransactionRepository(storage: storage),
      );
      final month = DateTime(2026, 2);
      await controller.load();
      expect(controller.savingsProgressPercent(month: month), isNull);

      await controller.setSavingsGoal(10000);
      expect(controller.savingsProgressPercent(month: month), isNull);
      Future<DemoTransaction> addRecord(
        String id,
        String type,
        int amountPaise,
      ) async {
        final record = DemoTransaction(
          id: id,
          description: id,
          amountPaise: amountPaise,
          category: 'Other',
          priority: 'Unclassified',
          date: '2026-02-10',
          type: type,
        );
        await controller.add(record);
        return record;
      }

      await addRecord('goal-income', 'Income', 20000);
      final expense = await addRecord('goal-expense', 'Expense', 17500);
      await addRecord('goal-transfer', 'Transfer', 50000);
      await addRecord('goal-refund', 'Refund', 50000);
      expect(controller.savingsProgressPercent(month: month), 25);
      expect(controller.savingsMilestoneTitle(month: month), 'Goal Builder');

      await controller.replace(expense.copyWith(amountPaise: 15000));
      expect(controller.savingsProgressPercent(month: month), 50);
      expect(controller.savingsMilestoneTitle(month: month), 'Steady Saver');

      await controller.replace(expense.copyWith(amountPaise: 12500));
      expect(controller.savingsProgressPercent(month: month), 75);
      expect(controller.savingsMilestoneTitle(month: month), 'Almost There');

      await controller.replace(expense.copyWith(amountPaise: 10000));
      expect(controller.savingsProgressPercent(month: month), 100);
      expect(controller.savingsMilestoneTitle(month: month), 'Goal Achiever');

      await controller.replace(expense.copyWith(amountPaise: 21000));
      expect(controller.savingsProgressPercent(month: month), 0);
      expect(controller.savingsMilestoneTitle(month: month), isNull);

      await controller.load();
      expect(controller.savingsGoalPaise, 10000);
      await controller.setSavingsGoal(null);
      expect(controller.savingsGoalPaise, isNull);
      expect(
        _TestSecureStorage._values[LocalTransactionRepository.savingsGoalKey],
        isNull,
      );
    },
  );

  test('invalid stored monthly savings goals are rejected', () async {
    final repository = LocalTransactionRepository(
      storage: const _TestSecureStorage(),
    );
    for (final value in ['0', '-1', 'not-an-amount', '100000001']) {
      _TestSecureStorage.setValue(
        LocalTransactionRepository.savingsGoalKey,
        value,
      );
      await expectLater(repository.readSavingsGoal(), throwsFormatException);
    }
    await expectLater(repository.writeSavingsGoal(0), throwsArgumentError);
  });

  test(
    'monthly totals exclude other months, transfers, refunds and invalid dates',
    () async {
      final controller = MvpController(
        transactions: LocalTransactionRepository(
          storage: const _TestSecureStorage(),
        ),
      );
      await controller.load();
      DemoTransaction record(String id, String date, String type, int amount) =>
          DemoTransaction(
            id: id,
            date: date,
            type: type,
            description: id,
            amountPaise: amount,
            category: 'Groceries',
            priority: 'Need',
          );
      for (final item in [
        record('expense', '2026-02-28', 'Expense', 12550),
        record('income', '2026-02-03', 'Income', 20000),
        record('transfer', '2026-02-04', 'Transfer', 7000),
        record('refund', '2026-02-05', 'Refund', 1000),
        record('other-month', '2026-01-31', 'Expense', 3000),
        record('invalid', '2026-02-30', 'Expense', 4000),
        record('undated', '', 'Expense', 5000),
      ]) {
        await controller.add(item);
      }
      final month = DateTime(2026, 2);
      expect(controller.totalForType('Expense', month: month), 12550);
      expect(controller.totalForType('Income', month: month), 20000);
      expect(controller.expenseForCategory('Groceries', month: month), 12550);
      expect(controller.expenseForPriority('Need', month: month), 12550);
      expect(DemoTransaction.isValidDate('2024-02-29'), isTrue);
      expect(DemoTransaction.isValidDate('2026-02-29'), isFalse);
    },
  );

  test('old transaction JSON migrates missing Phase 2 fields', () async {
    _TestSecureStorage.setValue(
      LocalTransactionRepository.transactionsKey,
      '[{"description":"Legacy Market","amountPaise":12550}]',
    );
    final repository = LocalTransactionRepository(
      storage: const _TestSecureStorage(),
    );
    final transactions = await repository.readAll();
    expect(transactions, hasLength(1));
    expect(transactions.single.id, 'Legacy Market');
    expect(transactions.single.category, 'Other');
    expect(transactions.single.priority, 'Unclassified');
    expect(transactions.single.source, 'Manual');
  });

  test('malformed secure JSON is rejected rather than replaced', () async {
    _TestSecureStorage.setValue(
      LocalTransactionRepository.transactionsKey,
      '{not-json',
    );
    _TestSecureStorage.setValue(
      LocalTransactionRepository.budgetsKey,
      '{not-json',
    );
    final repository = LocalTransactionRepository(
      storage: const _TestSecureStorage(),
    );
    await expectLater(repository.readAll(), throwsFormatException);
    await expectLater(repository.readBudgets(), throwsFormatException);
    expect(
      _TestSecureStorage._values[LocalTransactionRepository.transactionsKey],
      '{not-json',
    );
    expect(
      _TestSecureStorage._values[LocalTransactionRepository.budgetsKey],
      '{not-json',
    );
  });

  test('rejects invalid records, budgets and schema versions', () async {
    final repository = LocalTransactionRepository(
      storage: const _TestSecureStorage(),
    );
    _TestSecureStorage.setValue(
      LocalTransactionRepository.transactionsKey,
      '[{"description":"Legacy","amountPaise":100},42]',
    );
    await expectLater(repository.readAll(), throwsFormatException);
    _TestSecureStorage.setValue(
      LocalTransactionRepository.budgetsKey,
      '{"Food":1.5}',
    );
    await expectLater(repository.readBudgets(), throwsFormatException);
    _TestSecureStorage.setValue(LocalTransactionRepository.migrationKey, '2');
    await expectLater(repository.readAll(), throwsFormatException);
  });

  test('failed load blocks mutations and preserves stored records', () async {
    const original = '[{"description":"Legacy","amountPaise":100}]';
    _TestSecureStorage.setValue(
      LocalTransactionRepository.transactionsKey,
      original,
    );
    _TestSecureStorage.failingReadKey = LocalTransactionRepository.budgetsKey;
    final controller = MvpController(
      transactions: LocalTransactionRepository(
        storage: const _TestSecureStorage(),
      ),
    );
    await expectLater(controller.load(), throwsStateError);
    await expectLater(
      controller.add(
        const DemoTransaction(
          id: 'new',
          description: 'New',
          amountPaise: 100,
          category: 'Other',
          priority: 'Need',
        ),
      ),
      throwsStateError,
    );
    expect(controller.items, isEmpty);
    expect(
      _TestSecureStorage._values[LocalTransactionRepository.transactionsKey],
      original,
    );
  });

  testWidgets('unreadable data blocks access and retry restores it', (
    tester,
  ) async {
    const original = '[{"description":"Legacy","amountPaise":100}]';
    _TestSecureStorage.setValue(
      LocalTransactionRepository.transactionsKey,
      original,
    );
    _TestSecureStorage.failingReadKey = LocalTransactionRepository.budgetsKey;
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Local data could not be opened'),
      findsOneWidget,
    );
    expect(find.text('Activity'), findsNothing);
    expect(
      _TestSecureStorage._values[LocalTransactionRepository.transactionsKey],
      original,
    );
    _TestSecureStorage.failingReadKey = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Activity'), findsOneWidget);
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Legacy'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Legacy'), findsOneWidget);
  });

  testWidgets('invalid lock setting blocks access', (tester) async {
    _TestSecureStorage.setValue(LocalProfileRepository.lockKey, 'invalid');
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Local data could not be opened'),
      findsOneWidget,
    );
    expect(find.text('Activity'), findsNothing);
  });

  testWidgets('profile read failure disables profile changes', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    _TestSecureStorage.failingReadKey = LocalProfileRepository.profileKey;
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Local profile could not be opened.'), findsOneWidget);
    expect(find.text('Register locally'), findsNothing);
    _TestSecureStorage.failingReadKey = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Register locally'), findsOneWidget);
  });

  test('failed writes block further changes until data is reloaded', () async {
    final controller = MvpController(
      transactions: LocalTransactionRepository(
        storage: const _TestSecureStorage(),
      ),
    );
    await controller.load();
    const first = DemoTransaction(
      id: 'first',
      description: 'First',
      amountPaise: 100,
      category: 'Other',
      priority: 'Need',
    );
    await controller.add(first);
    final original =
        _TestSecureStorage._values[LocalTransactionRepository.transactionsKey];
    _TestSecureStorage.failingWriteKey =
        LocalTransactionRepository.transactionsKey;
    await expectLater(controller.remove('first'), throwsStateError);
    expect(controller.items, [first]);
    expect(controller.writeFailed, isTrue);
    expect(controller.loaded, isFalse);
    expect(
      _TestSecureStorage._values[LocalTransactionRepository.transactionsKey],
      original,
    );
    await expectLater(controller.setBudget('Other', 100), throwsStateError);
    _TestSecureStorage.failingWriteKey = null;
    await controller.load();
    expect(controller.items.single.id, 'first');
    expect(controller.writeFailed, isFalse);
  });

  test('ambiguous write failures reload what was actually persisted', () async {
    final controller = MvpController(
      transactions: LocalTransactionRepository(
        storage: const _TestSecureStorage(),
      ),
    );
    await controller.load();
    _TestSecureStorage.failingWriteKey = LocalTransactionRepository.budgetsKey;
    _TestSecureStorage.failAfterWrite = true;
    await expectLater(controller.setBudget('Other', 12550), throwsStateError);
    expect(controller.budgets, isEmpty);
    expect(controller.loaded, isFalse);
    _TestSecureStorage.failingWriteKey = null;
    await controller.load();
    expect(controller.budgets['Other'], 12550);
  });

  test(
    'overlapping changes are persisted in order without losing updates',
    () async {
      final controller = MvpController(
        transactions: LocalTransactionRepository(
          storage: const _TestSecureStorage(),
        ),
      );
      await controller.load();
      _TestSecureStorage.blockedWriteKey =
          LocalTransactionRepository.transactionsKey;
      final gate = Completer<void>();
      _TestSecureStorage.writeGate = gate;
      const first = DemoTransaction(
        id: 'first',
        description: 'First',
        amountPaise: 100,
        category: 'Other',
        priority: 'Need',
      );
      const second = DemoTransaction(
        id: 'second',
        description: 'Second',
        amountPaise: 200,
        category: 'Other',
        priority: 'Need',
      );
      final one = controller.add(first);
      final two = controller.add(second);
      await Future<void>.delayed(Duration.zero);
      expect(controller.items, isEmpty);
      gate.complete();
      await Future.wait([one, two]);
      await controller.load();
      expect(controller.items.map((item) => item.id), ['second', 'first']);
    },
  );

  testWidgets('failed transaction save shows reload screen', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add expense'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Description'),
      'Example',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Amount (INR)'),
      '1.00',
    );
    final accountField = find.byKey(const ValueKey('transaction-account'));
    await tester.ensureVisible(accountField);
    await tester.tap(accountField);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cash').last);
    await tester.pumpAndSettle();
    _TestSecureStorage.failingWriteKey =
        LocalTransactionRepository.transactionsKey;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('The change could not be confirmed'),
      findsOneWidget,
    );
    expect(find.text('Activity'), findsNothing);
    _TestSecureStorage.failingWriteKey = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Activity'), findsOneWidget);
  });

  testWidgets('transaction date defaults to today and opens a date picker', (
    tester,
  ) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add expense'));
    await tester.pumpAndSettle();

    final dateField = find.widgetWithText(TextFormField, 'Date (YYYY-MM-DD)');
    await tester.ensureVisible(dateField);
    final controller = tester.widget<TextFormField>(dateField).controller!;
    final today = DateTime.now();
    expect(
      controller.text,
      '${today.year.toString().padLeft(4, '0')}-'
      '${today.month.toString().padLeft(2, '0')}-'
      '${today.day.toString().padLeft(2, '0')}',
    );

    await tester.tap(dateField);
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  testWidgets(
    'dictation fills words and digits and preserves today without a date',
    (tester) async {
      const channel = MethodChannel('truenorthspend/input');
      var transcript =
          'I spent one hundred and twenty five rupees at Green Market';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'transcribe') return transcript;
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add expense'));
      await tester.pumpAndSettle();

      final dateField = find.widgetWithText(TextFormField, 'Date (YYYY-MM-DD)');
      final today = DateTime.now();
      final expectedToday =
          '${today.year.toString().padLeft(4, '0')}-'
          '${today.month.toString().padLeft(2, '0')}-'
          '${today.day.toString().padLeft(2, '0')}';
      final dateController = tester
          .widget<TextFormField>(dateField)
          .controller!;
      expect(dateController.text, expectedToday);

      final dictateButton = find.text('Dictate fields');
      await tester.ensureVisible(dictateButton);
      await tester.tap(dictateButton);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.widgetWithText(TextFormField, 'Description'),
            )
            .controller!
            .text,
        'Green Market',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.widgetWithText(TextFormField, 'Amount (INR)'),
            )
            .controller!
            .text,
        '125',
      );
      expect(dateController.text, expectedToday);

      transcript = 'Paid ₹1,250.50 at City Cafe';
      await tester.ensureVisible(dictateButton);
      await tester.tap(dictateButton);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.widgetWithText(TextFormField, 'Description'),
            )
            .controller!
            .text,
        'City Cafe',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.widgetWithText(TextFormField, 'Amount (INR)'),
            )
            .controller!
            .text,
        '1250.50',
      );
      expect(dateController.text, expectedToday);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
    },
  );

  test('interrupted deletion can resume from each storage failure', () async {
    for (final failingKey in [
      LocalTransactionRepository.transactionsKey,
      LocalTransactionRepository.budgetsKey,
      LocalTransactionRepository.savingsGoalKey,
      LocalTransactionRepository.migrationKey,
      LocalProfileRepository.profileKey,
      LocalProfileRepository.lockKey,
      LocalProfileRepository.deletionKey,
    ]) {
      _TestSecureStorage._values.clear();
      _TestSecureStorage.failingDeleteKey = null;
      _TestSecureStorage.failingWriteKey = null;
      const storage = _TestSecureStorage();
      final profile = LocalProfileRepository(storage: storage);
      final controller = MvpController(
        transactions: LocalTransactionRepository(storage: storage),
      );
      await controller.load();
      await profile.write(
        const DemoProfile(
          name: 'Alex Example',
          email: 'alex@example.com',
          phone: '0000000000',
        ),
      );
      await profile.markFirstTimeGuideComplete();
      await profile.setLockEnabled(true);
      await controller.add(
        const DemoTransaction(
          id: 'one',
          description: 'Example',
          amountPaise: 100,
          category: 'Other',
          priority: 'Need',
        ),
      );
      await controller.setBudget('Other', 200);
      await controller.setSavingsGoal(10000);
      if (failingKey == LocalProfileRepository.lockKey) {
        _TestSecureStorage.failingWriteKey = failingKey;
      } else {
        _TestSecureStorage.failingDeleteKey = failingKey;
      }
      await expectLater(controller.deleteAllData(profile), throwsStateError);
      expect(await profile.deletionPending(), isTrue, reason: failingKey);
      expect(controller.loaded, isFalse, reason: failingKey);
      _TestSecureStorage.failingDeleteKey = null;
      _TestSecureStorage.failingWriteKey = null;
      final restarted = MvpController(
        transactions: LocalTransactionRepository(storage: storage),
      );
      await restarted.resumeDeletion(profile);
      expect(await profile.deletionPending(), isFalse, reason: failingKey);
      expect(await profile.read(), isNull, reason: failingKey);
      expect(await profile.isLockEnabled(), isFalse, reason: failingKey);
      await restarted.load();
      expect(restarted.items, isEmpty, reason: failingKey);
      expect(restarted.budgets, isEmpty, reason: failingKey);
      expect(restarted.savingsGoalPaise, isNull, reason: failingKey);
    }
  });

  testWidgets('pending deletion blocks data access and can be resumed', (
    tester,
  ) async {
    _TestSecureStorage.setValue(LocalProfileRepository.deletionKey, 'true');
    _TestSecureStorage.setValue(
      LocalTransactionRepository.transactionsKey,
      '[{"description":"Legacy","amountPaise":100}]',
    );
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    expect(
      find.textContaining('An earlier deletion was interrupted'),
      findsOneWidget,
    );
    expect(find.text('Activity'), findsNothing);
    await tester.tap(find.text('Resume deletion'));
    await tester.pumpAndSettle();
    expect(find.text('Activity'), findsOneWidget);
    expect(
      _TestSecureStorage._values[LocalTransactionRepository.transactionsKey],
      isNull,
    );
    expect(
      _TestSecureStorage._values[LocalProfileRepository.deletionKey],
      isNull,
    );
  });

  testWidgets('lock covers inactive app and ignores authentication overlays', (
    tester,
  ) async {
    _TestSecureStorage.setValue(LocalProfileRepository.lockKey, 'true');
    final firstAuth = Completer<bool>();
    final secondAuth = Completer<bool>();
    var attempts = 0;
    const storage = _TestSecureStorage();
    await tester.pumpWidget(
      FinAdvisorApp(
        checkAppLock: true,
        controller: MvpController(
          transactions: LocalTransactionRepository(storage: storage),
        ),
        profileRepository: LocalProfileRepository(storage: storage),
        authenticate: () => (++attempts == 1 ? firstAuth : secondAuth).future,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('TrueNorthSpend is locked'), findsOneWidget);
    await tester.tap(find.text('Unlock with device access'));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    firstAuth.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('Activity'), findsOneWidget);
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add expense'));
    await tester.pumpAndSettle();
    expect(find.text('Add fictional transaction'), findsOneWidget);
    expect(find.text('Dictate fields'), findsOneWidget);
    expect(find.text('Record voice note'), findsOneWidget);
    expect(find.text('Scan receipt or bill'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('TrueNorthSpend is locked'), findsOneWidget);
    expect(find.text('Add fictional transaction'), findsNothing);
    await tester.tap(find.text('Unlock with device access'));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    secondAuth.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('TrueNorthSpend is locked'), findsOneWidget);
  });

  testWidgets('profile write failure blocks app until reload', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Register locally'));
    await tester.pumpAndSettle();
    _TestSecureStorage.failingWriteKey = LocalProfileRepository.profileKey;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('The change could not be confirmed'),
      findsOneWidget,
    );
    _TestSecureStorage.failingWriteKey = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Activity'), findsOneWidget);
  });

  testWidgets(
    'disabling lock requires authentication and updates lifecycle state',
    (tester) async {
      _TestSecureStorage.setValue(LocalProfileRepository.lockKey, 'true');
      final confirm = Completer<bool>();
      var attempts = 0;
      const storage = _TestSecureStorage();
      await tester.pumpWidget(
        FinAdvisorApp(
          checkAppLock: true,
          controller: MvpController(
            transactions: LocalTransactionRepository(storage: storage),
          ),
          profileRepository: LocalProfileRepository(storage: storage),
          authenticate: () =>
              ++attempts == 1 ? Future.value(true) : confirm.future,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unlock with device access'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Device app lock'));
      await tester.pump();
      expect(
        await LocalProfileRepository(storage: storage).isLockEnabled(),
        isTrue,
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.text('TrueNorthSpend is locked'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      confirm.complete(true);
      await tester.pumpAndSettle();
      expect(
        await LocalProfileRepository(storage: storage).isLockEnabled(),
        isFalse,
      );
      expect(find.text('Your profile'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.text('TrueNorthSpend is locked'), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    },
  );

  testWidgets('confirmed deletion clears local data without extra auth', (
    tester,
  ) async {
    const storage = _TestSecureStorage();
    var attachmentsDeleted = false;
    var authenticationCalled = false;
    final controller = MvpController(
      transactions: LocalTransactionRepository(storage: storage),
      deleteAttachments: () async {
        attachmentsDeleted = true;
      },
    );
    final profile = LocalProfileRepository(storage: storage);
    await profile.write(
      const DemoProfile(
        name: 'Alex Example',
        email: 'alex@example.com',
        phone: '0000000000',
      ),
    );
    await profile.markFirstTimeGuideComplete();
    await tester.pumpWidget(
      FinAdvisorApp(
        controller: controller,
        profileRepository: profile,
        authenticate: () async {
          authenticationCalled = true;
          return false;
        },
      ),
    );
    await tester.pumpAndSettle();
    await controller.setSavingsGoal(10000);
    await controller.add(
      const DemoTransaction(
        id: 'one',
        description: 'Example',
        amountPaise: 100,
        category: 'Other',
        priority: 'Need',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delete all local data'));
    await tester.tap(find.text('Delete all local data'));
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot be undone'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(controller.items, hasLength(1));
    await tester.tap(find.text('Delete all local data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete permanently'));
    await tester.pumpAndSettle();
    expect(await profile.read(), isNull);
    expect(await profile.deletionPending(), isFalse);
    expect(controller.items, isEmpty);
    expect(controller.savingsGoalPaise, isNull);
    expect(attachmentsDeleted, isTrue);
    expect(authenticationCalled, isFalse);
    expect(
      _TestSecureStorage._values[LocalTransactionRepository.transactionsKey],
      isNull,
    );
    expect(
      await LocalTransactionRepository(storage: storage).readAll(),
      isEmpty,
    );
    expect(
      _TestSecureStorage._values[LocalTransactionRepository.savingsGoalKey],
      isNull,
    );
    expect(await profile.hasCompletedFirstTimeGuide(), isFalse);
    expect(find.text('Register locally'), findsOneWidget);
  });
}

class _TestSecureStorage implements FlutterSecureStorage {
  const _TestSecureStorage();

  static final Map<String, String> _values = {};
  static String? failingReadKey;
  static String? failingWriteKey;
  static bool failAfterWrite = false;
  static String? blockedWriteKey;
  static Completer<void>? writeGate;
  static String? failingDeleteKey;

  static void setValue(String key, String value) {
    _values[key] = value;
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (key == blockedWriteKey) await writeGate!.future;
    if (key == failingWriteKey && !failAfterWrite) {
      throw StateError('Simulated storage write failure');
    }
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
    if (key == failingWriteKey && failAfterWrite) {
      throw StateError('Simulated failure after storage write');
    }
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (key == failingReadKey) {
      throw StateError('Simulated storage read failure');
    }
    return _values[key];
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (key == failingDeleteKey) {
      throw StateError('Simulated storage delete failure');
    }
    _values.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
