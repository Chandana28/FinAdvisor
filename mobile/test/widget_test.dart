import 'dart:convert';

import 'package:finadvisor/main.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    _TestSecureStorage._values.clear();
    _TestSecureStorage.failingReadKey = null;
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
    expect(find.text('₹0.00'), findsWidgets);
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
    await tester.tap(find.text('Profile'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Your profile'), findsOneWidget);
    expect(find.text('Register locally'), findsOneWidget);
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
      id: 'test-1',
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

    final unterminated = CsvImportParser.parse(
      utf8.encode('date,description,amount\n2026-11-25,"Green Market,125.50\n'),
    );
    expect(unterminated.errors, contains('Unterminated quoted CSV field'));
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
    expect(controller.expenseForCategory('Groceries'), 12550);
    expect(controller.budgets['Groceries'], 10000);
  });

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
}

class _TestSecureStorage implements FlutterSecureStorage {
  const _TestSecureStorage();

  static final Map<String, String> _values = {};
  static String? failingReadKey;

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
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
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
    _values.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
