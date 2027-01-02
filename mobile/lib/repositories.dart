import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models.dart';

class LocalProfileRepository {
  LocalProfileRepository({FlutterSecureStorage? storage})
    : storage = storage ?? const FlutterSecureStorage();

  static const profileKey = 'finadvisor_demo_profile';
  static const lockKey = 'finadvisor_app_lock_enabled';
  static const deletionKey = 'finadvisor_deletion_pending';
  static const firstTimeGuideKey = 'finadvisor_first_time_guide_complete';
  final FlutterSecureStorage storage;

  Future<DemoProfile?> read() async {
    final stored = await storage.read(key: profileKey);
    if (stored == null) return null;
    return DemoProfile.fromJson(jsonDecode(stored) as Map<String, dynamic>);
  }

  Future<void> write(DemoProfile profile) async {
    await storage.write(key: profileKey, value: jsonEncode(profile.toJson()));
  }

  Future<bool> hasCompletedFirstTimeGuide() async {
    final value = await storage.read(key: firstTimeGuideKey);
    if (value == null || value == 'false') return false;
    if (value == 'true') return true;
    throw const FormatException('Invalid first-time guide setting');
  }

  Future<void> markFirstTimeGuideComplete() =>
      storage.write(key: firstTimeGuideKey, value: 'true');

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
    await storage.delete(key: firstTimeGuideKey);
  }

  Future<bool> deletionPending() async {
    final value = await storage.read(key: deletionKey);
    if (value == null) return false;
    if (value == 'true') return true;
    throw const FormatException('Invalid deletion state');
  }

  Future<void> markDeletionPending() =>
      storage.write(key: deletionKey, value: 'true');

  Future<void> clearDeletionPending() => storage.delete(key: deletionKey);
}

class LocalTransactionRepository {
  LocalTransactionRepository({FlutterSecureStorage? storage})
    : storage = storage ?? const FlutterSecureStorage();

  static const transactionsKey = 'finadvisor_demo_transactions';
  static const budgetsKey = 'finadvisor_demo_budgets';
  static const savingsGoalKey = 'finadvisor_demo_monthly_savings_goal';
  static const categoriesKey = 'finadvisor_demo_categories';
  static const budgetNotificationsKey = 'finadvisor_budget_notifications';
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

  Future<({List<String> active, List<String> archived})>
  readCategories() async {
    final stored = await storage.read(key: categoriesKey);
    if (stored == null) {
      return (
        active: List<String>.of(defaultTransactionCategories),
        archived: <String>[],
      );
    }
    final decoded = jsonDecode(stored);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid category data');
    }
    final active = _readCategoryNames(decoded['active']);
    final archived = _readCategoryNames(decoded['archived']);
    final all = [...active, ...archived];
    if (!active.contains('Other') ||
        all.length > 50 ||
        all.map((name) => name.toLowerCase()).toSet().length != all.length) {
      throw const FormatException('Invalid category data');
    }
    return (active: active, archived: archived);
  }

  List<String> _readCategoryNames(Object? value) {
    if (value is! List || value.any((name) => name is! String)) {
      throw const FormatException('Invalid category data');
    }
    final names = value.cast<String>();
    if (names.any(
      (name) =>
          name.trim() != name ||
          name.isEmpty ||
          name.length > 30 ||
          RegExp(r'[\x00-\x1f]').hasMatch(name),
    )) {
      throw const FormatException('Invalid category data');
    }
    return List<String>.of(names);
  }

  Future<void> writeCategories({
    required List<String> active,
    required List<String> archived,
  }) async {
    await storage.write(
      key: categoriesKey,
      value: jsonEncode({'active': active, 'archived': archived}),
    );
  }

  Future<bool> readBudgetNotificationsEnabled() async {
    final value = await storage.read(key: budgetNotificationsKey);
    if (value == null || value == 'false') return false;
    if (value == 'true') return true;
    throw const FormatException('Invalid budget notification setting');
  }

  Future<void> writeBudgetNotificationsEnabled(bool enabled) =>
      storage.write(key: budgetNotificationsKey, value: enabled.toString());

  Future<int?> readSavingsGoal() async {
    final stored = await storage.read(key: savingsGoalKey);
    if (stored == null) return null;
    final goal = int.tryParse(stored);
    if (goal == null || goal <= 0 || goal > 100000000) {
      throw const FormatException('Invalid monthly savings goal');
    }
    return goal;
  }

  Future<void> writeSavingsGoal(int? amountPaise) async {
    if (amountPaise == null) {
      await storage.delete(key: savingsGoalKey);
      return;
    }
    if (amountPaise <= 0 || amountPaise > 100000000) {
      throw ArgumentError.value(
        amountPaise,
        'amountPaise',
        'must be between 1 and 100000000',
      );
    }
    await storage.write(key: savingsGoalKey, value: amountPaise.toString());
  }

  Future<void> deleteAll() async {
    await storage.delete(key: transactionsKey);
    await storage.delete(key: budgetsKey);
    await storage.delete(key: savingsGoalKey);
    await storage.delete(key: categoriesKey);
    await storage.delete(key: budgetNotificationsKey);
    await storage.delete(key: migrationKey);
    if (await storage.read(key: transactionsKey) != null) {
      throw StateError('Transactions remain after local data deletion');
    }
  }
}

class MvpController extends ChangeNotifier {
  MvpController({
    LocalTransactionRepository? transactions,
    this.deleteAttachments,
  }) : transactions = transactions ?? LocalTransactionRepository();

  final LocalTransactionRepository transactions;
  final Future<void> Function()? deleteAttachments;
  List<DemoTransaction> items = [];
  Map<String, int> budgets = {};
  int? savingsGoalPaise;
  List<String> categories = List<String>.of(defaultTransactionCategories);
  List<String> archivedCategories = [];
  bool budgetNotificationsEnabled = false;
  bool loaded = false;
  bool writeFailed = false;
  bool deleting = false;
  Future<void> _pending = Future<void>.value();

  Future<void> _serialize(Future<void> Function() operation) {
    final result = _pending.then((_) => operation());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> load() => _serialize(() async {
    loaded = false;
    final loadedItems = await transactions.readAll();
    final loadedBudgets = await transactions.readBudgets();
    final loadedSavingsGoal = await transactions.readSavingsGoal();
    final loadedCategories = await transactions.readCategories();
    final notificationsEnabled = await transactions
        .readBudgetNotificationsEnabled();
    items = loadedItems;
    budgets = loadedBudgets;
    savingsGoalPaise = loadedSavingsGoal;
    categories = loadedCategories.active;
    archivedCategories = loadedCategories.archived;
    budgetNotificationsEnabled = notificationsEnabled;
    loaded = true;
    writeFailed = false;
    notifyListeners();
  });

  void _requireLoaded() {
    if (!loaded) throw StateError('Local data has not been loaded');
  }

  Future<void> _mutate(
    Future<void> Function() operation, {
    bool deletion = false,
  }) {
    if (deleting && !deletion) {
      return Future<void>.error(StateError('Deletion is in progress'));
    }
    return _serialize(() async {
      _requireLoaded();
      try {
        await operation();
        notifyListeners();
      } catch (_) {
        loaded = false;
        writeFailed = true;
        notifyListeners();
        rethrow;
      }
    });
  }

  Future<void> add(DemoTransaction transaction) => _mutate(() async {
    final updated = [transaction, ...items];
    await transactions.writeAll(updated);
    items = updated;
  });

  Future<void> replace(DemoTransaction transaction) => _mutate(() async {
    final updated = List<DemoTransaction>.of(items);
    final index = updated.indexWhere((item) => item.id == transaction.id);
    if (index >= 0) {
      final original = updated[index];
      final transferGroupId = original.transferGroupId;
      final invalidatesLink =
          transferGroupId != null &&
          (transaction.transferGroupId != transferGroupId ||
              transaction.type != original.type ||
              transaction.date != original.date ||
              transaction.amountPaise != original.amountPaise ||
              transaction.accountType != original.accountType ||
              transaction.transferDirection != original.transferDirection);
      for (var itemIndex = 0; itemIndex < updated.length; itemIndex++) {
        final item = updated[itemIndex];
        if (item.id == transaction.id) {
          updated[itemIndex] = invalidatesLink
              ? transaction.copyWith(clearTransferGroup: true)
              : transaction;
        } else if (invalidatesLink && item.transferGroupId == transferGroupId) {
          updated[itemIndex] = item.copyWith(clearTransferGroup: true);
        }
      }
    }
    await transactions.writeAll(updated);
    items = updated;
  });

  Future<void> remove(String id) => _mutate(() async {
    final removed = items.where((item) => item.id == id).firstOrNull;
    final updated = items
        .where((item) => item.id != id)
        .map(
          (item) =>
              removed?.transferGroupId != null &&
                  item.transferGroupId == removed!.transferGroupId
              ? item.copyWith(clearTransferGroup: true)
              : item,
        )
        .toList();
    await transactions.writeAll(updated);
    items = updated;
  });

  Future<void> importRows(List<CsvImportRow> rows, {String source = 'CSV'}) =>
      _mutate(() async {
        final existingIds = items.map((item) => item.id).toSet();
        var nextId = DateTime.now().microsecondsSinceEpoch;
        final importId = 'import-$nextId';
        final added = rows.where((row) => row.included).map((row) {
          String id;
          do {
            id = 'csv-${nextId++}';
          } while (!existingIds.add(id));
          return DemoTransaction(
            id: id,
            date: row.date,
            description: row.description,
            amountPaise: row.amountPaise,
            category: row.category,
            priority: row.priority,
            accountType: row.accountType,
            type: row.type,
            transferDirection: row.transferDirection,
            source: source,
            importId: importId,
          );
        }).toList();
        final updated = [...added, ...items];
        await transactions.writeAll(updated);
        items = updated;
      });

  Iterable<String> get importIds =>
      items.map((item) => item.importId).whereType<String>().toSet();

  Future<void> undoImport(String importId) => _mutate(() async {
    final removedTransferGroups = items
        .where((item) => item.importId == importId)
        .map((item) => item.transferGroupId)
        .whereType<String>()
        .toSet();
    final updated = items
        .where((item) => item.importId != importId)
        .map(
          (item) => removedTransferGroups.contains(item.transferGroupId)
              ? item.copyWith(clearTransferGroup: true)
              : item,
        )
        .toList();
    await transactions.writeAll(updated);
    items = updated;
  });

  bool canLinkTransfers(DemoTransaction first, DemoTransaction second) =>
      first.id != second.id &&
      first.type == 'Transfer' &&
      second.type == 'Transfer' &&
      first.transferGroupId == null &&
      second.transferGroupId == null &&
      first.date == second.date &&
      DemoTransaction.isValidDate(first.date) &&
      first.amountPaise == second.amountPaise &&
      first.accountType != second.accountType &&
      const {'Cash', 'UPI'}.contains(first.accountType) &&
      const {'Cash', 'UPI'}.contains(second.accountType) &&
      ((first.transferDirection == 'Outgoing' &&
              second.transferDirection == 'Incoming') ||
          (first.transferDirection == 'Incoming' &&
              second.transferDirection == 'Outgoing'));

  List<DemoTransaction> linkableTransferCandidates(
    DemoTransaction transaction,
  ) => items
      .where((item) => canLinkTransfers(transaction, item))
      .toList(growable: false);

  String transferRouteFor(DemoTransaction transaction) {
    final groupId = transaction.transferGroupId;
    if (groupId == null) {
      return 'Unlinked transfer · ${transaction.accountType} · '
          '${transaction.transferDirection}';
    }
    final members = items
        .where((item) => item.transferGroupId == groupId)
        .toList(growable: false);
    if (members.length != 2) return 'Transfer link needs review';
    final outgoing = members
        .where((item) => item.transferDirection == 'Outgoing')
        .firstOrNull;
    final incoming = members
        .where((item) => item.transferDirection == 'Incoming')
        .firstOrNull;
    if (outgoing == null ||
        incoming == null ||
        outgoing.type != 'Transfer' ||
        incoming.type != 'Transfer' ||
        outgoing.date != incoming.date ||
        !DemoTransaction.isValidDate(outgoing.date) ||
        outgoing.amountPaise != incoming.amountPaise ||
        !const {'Cash', 'UPI'}.contains(outgoing.accountType) ||
        !const {'Cash', 'UPI'}.contains(incoming.accountType) ||
        outgoing.accountType == incoming.accountType) {
      return 'Transfer link needs review';
    }
    return '${outgoing.accountType} → ${incoming.accountType} · Linked';
  }

  Future<void> linkTransferRows(String firstId, String secondId) => _serialize(
    () async {
      _requireLoaded();
      final first = items.where((item) => item.id == firstId).firstOrNull;
      final second = items.where((item) => item.id == secondId).firstOrNull;
      if (first == null || second == null || !canLinkTransfers(first, second)) {
        throw ArgumentError(
          'Transfers must have matching date and amount, opposite '
          'directions, different Cash/UPI accounts, and no existing link.',
        );
      }

      var groupId = 'transfer-${DateTime.now().microsecondsSinceEpoch}';
      var collisionIndex = 0;
      final existingGroupIds = items
          .map((item) => item.transferGroupId)
          .whereType<String>()
          .toSet();
      while (existingGroupIds.contains(groupId)) {
        groupId =
            'transfer-${DateTime.now().microsecondsSinceEpoch}-'
            '${collisionIndex++}';
      }
      final updated = items
          .map(
            (item) => item.id == firstId || item.id == secondId
                ? item.copyWith(transferGroupId: groupId)
                : item,
          )
          .toList();
      try {
        await transactions.writeAll(updated);
        items = updated;
        notifyListeners();
      } catch (_) {
        loaded = false;
        writeFailed = true;
        notifyListeners();
        rethrow;
      }
    },
  );

  Future<void> unlinkTransfer(String transferGroupId) => _mutate(() async {
    final updated = items
        .map(
          (item) => item.transferGroupId == transferGroupId
              ? item.copyWith(clearTransferGroup: true)
              : item,
        )
        .toList();
    await transactions.writeAll(updated);
    items = updated;
  });

  Future<void> setBudget(String category, int amountPaise) => _mutate(() async {
    final updated = Map<String, int>.of(budgets);
    if (amountPaise <= 0) {
      updated.remove(category);
    } else {
      updated[category] = amountPaise;
    }
    await transactions.writeBudgets(updated);
    budgets = updated;
  });

  Future<void> addCategory(String rawName) {
    final name = rawName.trim();
    if (name.isEmpty ||
        name.length > 30 ||
        RegExp(r'[\x00-\x1f]').hasMatch(name) ||
        [...categories, ...archivedCategories]
            .where((existing) => existing.toLowerCase() == name.toLowerCase())
            .isNotEmpty ||
        categories.length + archivedCategories.length >= 50) {
      throw ArgumentError.value(
        rawName,
        'name',
        'Invalid or duplicate category',
      );
    }
    return _mutate(() async {
      final updated = [...categories, name];
      await transactions.writeCategories(
        active: updated,
        archived: archivedCategories,
      );
      categories = updated;
    });
  }

  Future<void> archiveCategory(String name) {
    if (name == 'Other' || !categories.contains(name)) {
      throw ArgumentError.value(name, 'name', 'Category cannot be archived');
    }
    return _mutate(() async {
      final active = categories.where((category) => category != name).toList();
      final archived = [...archivedCategories, name];
      await transactions.writeCategories(active: active, archived: archived);
      categories = active;
      archivedCategories = archived;
    });
  }

  Future<void> restoreCategory(String name) {
    if (!archivedCategories.contains(name) || categories.length >= 50) {
      throw ArgumentError.value(name, 'name', 'Category cannot be restored');
    }
    return _mutate(() async {
      final active = [...categories, name];
      final archived = archivedCategories
          .where((category) => category != name)
          .toList();
      await transactions.writeCategories(active: active, archived: archived);
      categories = active;
      archivedCategories = archived;
    });
  }

  Future<void> setBudgetNotificationsEnabled(bool enabled) => _mutate(() async {
    await transactions.writeBudgetNotificationsEnabled(enabled);
    budgetNotificationsEnabled = enabled;
  });

  Future<void> setSavingsGoal(int? amountPaise) => _mutate(() async {
    await transactions.writeSavingsGoal(amountPaise);
    savingsGoalPaise = amountPaise;
  });

  Future<void> _finishDeletion(LocalProfileRepository profile) async {
    await transactions.deleteAll();
    await deleteAttachments?.call();
    await profile.delete();
    await profile.setLockEnabled(false);
    await profile.clearDeletionPending();
    items = [];
    budgets = {};
    savingsGoalPaise = null;
    categories = List<String>.of(defaultTransactionCategories);
    archivedCategories = [];
    budgetNotificationsEnabled = false;
  }

  Future<void> deleteAllData(LocalProfileRepository profile) {
    if (deleting) {
      return Future<void>.error(StateError('Deletion is in progress'));
    }
    deleting = true;
    notifyListeners();
    return _mutate(() async {
      await profile.markDeletionPending();
      await _finishDeletion(profile);
    }, deletion: true).whenComplete(() {
      deleting = false;
      notifyListeners();
    });
  }

  Future<void> resumeDeletion(LocalProfileRepository profile) =>
      _serialize(() async {
        try {
          if (!await profile.deletionPending()) {
            throw StateError('No deletion is pending');
          }
          await _finishDeletion(profile);
          writeFailed = false;
          notifyListeners();
        } catch (_) {
          loaded = false;
          writeFailed = true;
          notifyListeners();
          rethrow;
        }
      });

  Iterable<DemoTransaction> itemsForMonth(DateTime month) {
    final prefix =
        '${month.year.toString().padLeft(4, '0')}-${month.month.toString().padLeft(2, '0')}-';
    return items.where(
      (item) =>
          item.date.startsWith(prefix) &&
          DemoTransaction.isValidDate(item.date),
    );
  }

  int totalForType(String type, {DateTime? month}) =>
      itemsForMonth(month ?? DateTime.now())
          .where((item) => item.type == type)
          .fold(0, (sum, item) => sum + item.amountPaise);

  int recordedNetSavings({DateTime? month}) =>
      totalForType('Income', month: month) -
      totalForType('Expense', month: month);

  int? savingsProgressPercent({DateTime? month}) {
    final goal = savingsGoalPaise;
    if (goal == null || totalForType('Income', month: month) == 0) return null;
    final recordedNet = recordedNetSavings(month: month);
    final progressPaise = recordedNet > 0 ? recordedNet : 0;
    if (progressPaise >= goal) return 100;
    return (progressPaise * 100) ~/ goal;
  }

  String? savingsMilestoneTitle({DateTime? month}) {
    final progress = savingsProgressPercent(month: month);
    if (progress == null || progress < 25) return null;
    if (progress >= 100) return 'Goal Achiever';
    if (progress >= 75) return 'Almost There';
    if (progress >= 50) return 'Steady Saver';
    return 'Goal Builder';
  }

  int expenseForCategory(String category, {DateTime? month}) =>
      itemsForMonth(month ?? DateTime.now())
          .where(
            (item) =>
                item.type == 'Expense' &&
                item.category.toLowerCase() == category.toLowerCase(),
          )
          .fold(0, (sum, item) => sum + item.amountPaise);

  int expenseForPriority(String priority, {DateTime? month}) =>
      itemsForMonth(month ?? DateTime.now())
          .where((item) => item.type == 'Expense' && item.priority == priority)
          .fold(0, (sum, item) => sum + item.amountPaise);

  int get totalBudgetPaise =>
      budgets.values.fold(0, (total, amount) => total + amount);

  int budgetedExpenseTotal({DateTime? month}) => budgets.keys.fold(
    0,
    (total, category) => total + expenseForCategory(category, month: month),
  );

  List<String> overBudgetCategories({DateTime? month}) => budgets.keys
      .where(
        (category) =>
            expenseForCategory(category, month: month) > budgets[category]!,
      )
      .toList();

  List<String> categoriesForMonth(DateTime month) {
    final result = <String>{...categories, ...budgets.keys};
    for (final item in itemsForMonth(month)) {
      if (item.type == 'Expense') result.add(item.category);
    }
    return result.toList();
  }

  List<String> get transactionCategories {
    final result = <String>{...categories};
    for (final item in items) {
      result.add(item.category);
    }
    return result.toList();
  }

  bool isDuplicate(CsvImportRow row) {
    final description = row.description.trim().toLowerCase();
    return items.any(
      (item) =>
          item.date == row.date &&
          item.description.trim().toLowerCase() == description &&
          item.amountPaise == row.amountPaise &&
          item.type == row.type &&
          (row.accountType == 'Unassigned' ||
              item.accountType == 'Unassigned' ||
              item.accountType == row.accountType) &&
          (row.transferDirection == 'Unspecified' ||
              item.transferDirection == 'Unspecified' ||
              item.transferDirection == row.transferDirection),
    );
  }

  void prepareImport(List<CsvImportRow> rows) {
    final seen = <(String, String, int, String, String, String)>{};
    for (final row in rows) {
      final key = (
        row.date,
        row.description.trim().toLowerCase(),
        row.amountPaise,
        row.type,
        row.accountType,
        row.transferDirection,
      );
      final repeatedInFile = !seen.add(key);
      row.duplicate = repeatedInFile || isDuplicate(row);
      final suggestedCategory = row.type == 'Expense'
          ? classifyCategory(row.description)
          : 'Other';
      row.category = categories.contains(suggestedCategory)
          ? suggestedCategory
          : 'Other';
      row.priority = row.type == 'Expense'
          ? classifyPriority(row.description)
          : 'Unclassified';
      if (row.duplicate) row.included = false;
    }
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
