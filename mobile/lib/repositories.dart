import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models.dart';

class LocalProfileRepository {
  LocalProfileRepository({FlutterSecureStorage? storage})
    : storage = storage ?? const FlutterSecureStorage();

  static const profileKey = 'finadvisor_demo_profile';
  static const lockKey = 'finadvisor_app_lock_enabled';
  final FlutterSecureStorage storage;

  Future<DemoProfile?> read() async {
    final stored = await storage.read(key: profileKey);
    if (stored == null) return null;
    return DemoProfile.fromJson(jsonDecode(stored) as Map<String, dynamic>);
  }

  Future<void> write(DemoProfile profile) async {
    await storage.write(key: profileKey, value: jsonEncode(profile.toJson()));
  }

  Future<bool> isLockEnabled() async {
    final value = await storage.read(key: lockKey);
    if (value == null || value == 'false') return false;
    if (value == 'true') return true;
    throw const FormatException('Invalid app-lock setting');
  }

  Future<void> setLockEnabled(bool enabled) async {
    await storage.write(key: lockKey, value: enabled ? 'true' : 'false');
  }

  Future<void> delete() async {
    await storage.delete(key: profileKey);
  }
}

class LocalTransactionRepository {
  LocalTransactionRepository({FlutterSecureStorage? storage})
    : storage = storage ?? const FlutterSecureStorage();

  static const transactionsKey = 'finadvisor_demo_transactions';
  static const budgetsKey = 'finadvisor_demo_budgets';
  static const migrationKey = 'finadvisor_data_schema';
  final FlutterSecureStorage storage;

  Future<void> ensureSchema({bool create = false}) async {
    final version = await storage.read(key: migrationKey);
    if (version != null && version != '1') {
      throw const FormatException('Unsupported data schema');
    }
    if (version == null && create) {
      await storage.write(key: migrationKey, value: '1');
    }
  }

  Future<List<DemoTransaction>> readAll() async {
    await ensureSchema();
    final stored = await storage.read(key: transactionsKey);
    if (stored == null) return [];
    final decoded = jsonDecode(stored);
    if (decoded is! List) {
      throw const FormatException('Invalid transaction data');
    }
    return decoded.map((value) {
      if (value is! Map<String, dynamic>) {
        throw const FormatException('Invalid transaction record');
      }
      return DemoTransaction.fromJson(value);
    }).toList();
  }

  Future<void> writeAll(List<DemoTransaction> transactions) async {
    await ensureSchema(create: true);
    await storage.write(
      key: transactionsKey,
      value: jsonEncode(
        transactions.map((transaction) => transaction.toJson()).toList(),
      ),
    );
  }

  Future<Map<String, int>> readBudgets() async {
    final stored = await storage.read(key: budgetsKey);
    if (stored == null) return {};
    final decoded = jsonDecode(stored);
    if (decoded is! Map<String, dynamic> ||
        decoded.values.any((value) => value is! int)) {
      throw const FormatException('Invalid budget data');
    }
    return decoded.map((key, value) => MapEntry(key, value as int));
  }

  Future<void> writeBudgets(Map<String, int> budgets) async {
    await storage.write(key: budgetsKey, value: jsonEncode(budgets));
  }

  Future<void> deleteAll() async {
    await storage.delete(key: transactionsKey);
    await storage.delete(key: budgetsKey);
    await storage.delete(key: migrationKey);
  }
}

class MvpController extends ChangeNotifier {
  MvpController({LocalTransactionRepository? transactions})
    : transactions = transactions ?? LocalTransactionRepository();

  final LocalTransactionRepository transactions;
  List<DemoTransaction> items = [];
  Map<String, int> budgets = {};
  bool loaded = false;

  Future<void> load() async {
    loaded = false;
    final loadedItems = await transactions.readAll();
    final loadedBudgets = await transactions.readBudgets();
    items = loadedItems;
    budgets = loadedBudgets;
    loaded = true;
    notifyListeners();
  }

  void _requireLoaded() {
    if (!loaded) throw StateError('Local data has not been loaded');
  }

  Future<void> add(DemoTransaction transaction) async {
    _requireLoaded();
    items.insert(0, transaction);
    await transactions.writeAll(items);
    notifyListeners();
  }

  Future<void> replace(DemoTransaction transaction) async {
    _requireLoaded();
    final index = items.indexWhere((item) => item.id == transaction.id);
    if (index >= 0) items[index] = transaction;
    await transactions.writeAll(items);
    notifyListeners();
  }

  Future<void> remove(String id) async {
    _requireLoaded();
    items.removeWhere((item) => item.id == id);
    await transactions.writeAll(items);
    notifyListeners();
  }

  Future<void> importRows(List<CsvImportRow> rows) async {
    _requireLoaded();
    final added = rows
        .where((row) => row.included)
        .map(
          (row) => DemoTransaction(
            id: '${row.date}-${row.description}-${row.amountPaise}-${items.length}',
            date: row.date,
            description: row.description,
            amountPaise: row.amountPaise,
            category: classifyCategory(row.description),
            priority: classifyPriority(row.description),
            type: 'Expense',
            source: 'CSV',
          ),
        )
        .toList();
    items.insertAll(0, added);
    await transactions.writeAll(items);
    notifyListeners();
  }

  Future<void> setBudget(String category, int amountPaise) async {
    _requireLoaded();
    if (amountPaise <= 0) {
      budgets.remove(category);
    } else {
      budgets[category] = amountPaise;
    }
    await transactions.writeBudgets(budgets);
    notifyListeners();
  }

  Future<void> deleteAllData() async {
    _requireLoaded();
    items.clear();
    budgets.clear();
    await transactions.deleteAll();
    notifyListeners();
  }

  int get totalExpensePaise => items
      .where((item) => item.type == 'Expense')
      .fold(0, (sum, item) => sum + item.amountPaise);

  int expenseForCategory(String category) => items
      .where(
        (item) =>
            item.type == 'Expense' &&
            item.category.toLowerCase() == category.toLowerCase(),
      )
      .fold(0, (sum, item) => sum + item.amountPaise);

  bool isDuplicate(CsvImportRow row) {
    final description = row.description.trim().toLowerCase();
    return items.any(
      (item) =>
          item.date == row.date &&
          item.description.trim().toLowerCase() == description &&
          item.amountPaise == row.amountPaise,
    );
  }

  static String classifyCategory(String description) {
    final text = description.toLowerCase();
    if (RegExp(r'\bgrocery|market|basket|food\b').hasMatch(text)) {
      return 'Groceries';
    }
    if (RegExp(r'\bcafe|coffee|restaurant|dining\b').hasMatch(text)) {
      return 'Dining';
    }
    if (RegExp(r'\buber|metro|bus|taxi|fuel|rail\b').hasMatch(text)) {
      return 'Transport';
    }
    if (RegExp(r'\brent|hospital|medicine|school|electricity\b')
        .hasMatch(text)) {
      return text.contains('rent')
          ? 'Housing'
          : text.contains('electricity')
          ? 'Utilities'
          : text.contains('school')
          ? 'Education'
          : text.contains('hospital') || text.contains('medicine')
          ? 'Health'
          : 'Other';
    }
    return 'Other';
  }

  static String classifyPriority(String description) {
    final text = description.toLowerCase();
    if (RegExp(
      r'\bgrocery|market|rent|utility|electricity|medicine|hospital|metro|bus|fuel|rail|school\b',
    ).hasMatch(text)) {
      return 'Need';
    }
    if (RegExp(r'\bcafe|coffee|restaurant|movie|gaming|entertainment\b')
        .hasMatch(text)) {
      return 'Want';
    }
    return 'Unclassified';
  }
}
