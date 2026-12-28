import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const FinAdvisorApp());

class FinAdvisorApp extends StatelessWidget {
  const FinAdvisorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FinAdvisor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff285a46),
          surface: const Color(0xfff8faf8),
        ),
        useMaterial3: true,
      ),
      home: const DemoHome(),
    );
  }
}

class DemoHome extends StatefulWidget {
  const DemoHome({super.key});

  @override
  State<DemoHome> createState() => _DemoHomeState();
}

class _DemoHomeState extends State<DemoHome> {
  int selectedPage = 0;

  @override
  Widget build(BuildContext context) {
    const pages = [OverviewPage(), ActivityPage(), PlanPage(), ProfilePage()];
    return Scaffold(
      appBar: AppBar(
        title: const Text('finadvisor'),
        actions: const [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Center(child: Text('DEMO MODE')),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: const Color(0xffe6f0e5),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: const Text(
              'Fictional data only. This is not a secure app.',
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(child: pages[selectedPage]),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedPage,
        onDestinationSelected: (index) => setState(() => selectedPage = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Activity',
          ),
          NavigationDestination(
            icon: Icon(Icons.track_changes_outlined),
            label: 'Plan',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('YOUR FINANCIAL OVERVIEW', style: theme.textTheme.labelSmall),
        const SizedBox(height: 8),
        Text('Good morning, Alex', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 6),
        const Text('A little clarity for your money, every day.'),
        const SizedBox(height: 24),
        Card(
          color: const Color(0xff285a46),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total spent this month',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '₹28,450.00',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Illustrative demo total',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('Recent transactions', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        const TransactionCard(),
        const SizedBox(height: 16),
        const Text(
          'Charts, import, editing, and financial calculations are not '
          'implemented in this mobile demo.',
        ),
      ],
    );
  }
}

class TransactionCard extends StatelessWidget {
  const TransactionCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.local_cafe_outlined),
            title: Text('The Coffee House'),
            subtitle: Text('Food & dining · Want'),
            trailing: Text('− ₹420.00'),
          ),
          ListTile(
            leading: Icon(Icons.shopping_basket_outlined),
            title: Text('Fresh Basket'),
            subtitle: Text('Groceries · Need'),
            trailing: Text('− ₹1,840.00'),
          ),
        ],
      ),
    );
  }
}

class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ManualActivityPage();
  }
}

class DemoTransaction {
  const DemoTransaction({
    required this.description,
    required this.amountPaise,
    required this.category,
    required this.priority,
  });

  final String description;
  final int amountPaise;
  final String category;
  final String priority;

  Map<String, dynamic> toJson() => {
    'description': description,
    'amountPaise': amountPaise,
    'category': category,
    'priority': priority,
  };

  factory DemoTransaction.fromJson(Map<String, dynamic> json) {
    return DemoTransaction(
      description: json['description'] as String,
      amountPaise: json['amountPaise'] as int,
      category: json['category'] as String,
      priority: json['priority'] as String,
    );
  }

  String get amountText {
    final rupees = amountPaise ~/ 100;
    final paise = amountPaise % 100;
    return '− ₹$rupees.${paise.toString().padLeft(2, '0')}';
  }

  static int? parseAmountPaise(String? value) {
    final normalized = (value ?? '').trim();
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(normalized)) return null;
    final parts = normalized.split('.');
    final rupees = int.tryParse(parts[0]);
    if (rupees == null) return null;
    final paise = parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0'));
    final total = rupees * 100 + paise;
    if (total <= 0 || total > 100000000) return null;
    return total;
  }
}

class LocalTransactionRepository {
  LocalTransactionRepository({FlutterSecureStorage? storage})
    : storage = storage ?? const FlutterSecureStorage();

  static const _transactionsKey = 'finadvisor_demo_transactions';
  final FlutterSecureStorage storage;

  Future<List<DemoTransaction>> readAll() async {
    final stored = await storage.read(key: _transactionsKey);
    if (stored == null) return [];
    final decoded = jsonDecode(stored) as List<dynamic>;
    return decoded
        .map((value) => DemoTransaction.fromJson(value as Map<String, dynamic>))
        .toList();
  }

  Future<void> writeAll(List<DemoTransaction> transactions) async {
    final encoded = jsonEncode(
      transactions.map((transaction) => transaction.toJson()).toList(),
    );
    await storage.write(key: _transactionsKey, value: encoded);
  }

  Future<void> deleteAll() async {
    await storage.delete(key: _transactionsKey);
  }
}

class CsvImportRow {
  CsvImportRow({
    required this.date,
    required this.description,
    required this.amountPaise,
    this.category = 'Other',
    this.priority = 'Unclassified',
    this.included = true,
  });

  final String date;
  final String description;
  final int amountPaise;
  String category;
  String priority;
  bool included;
}

class CsvParseResult {
  CsvParseResult({required this.rows, required this.errors});

  final List<CsvImportRow> rows;
  final List<String> errors;
}

class CsvImportParser {
  static CsvParseResult parse(List<int> bytes) {
    if (bytes.length > 100 * 1024) {
      return CsvParseResult(rows: [], errors: ['File exceeds 100 KB']);
    }

    String text;
    try {
      text = utf8.decode(bytes, allowMalformed: false);
    } on FormatException {
      return CsvParseResult(rows: [], errors: ['File is not valid UTF-8']);
    }
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    text = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final records = _parseRecords(text);
    if (records.isEmpty) {
      return CsvParseResult(rows: [], errors: ['File is empty']);
    }

    final header = records.first.fields;
    if (header.length != 3 ||
        header[0] != 'date' ||
        header[1] != 'description' ||
        header[2] != 'amount') {
      return CsvParseResult(
        rows: [],
        errors: ['Header must be exactly date,description,amount'],
      );
    }

    final rows = <CsvImportRow>[];
    final errors = <String>[];
    for (var index = 1; index < records.length; index++) {
      final record = records[index];
      var valid = true;
      if (record.fields.length != 3) {
        errors.add('Row ${record.line}: expected 3 columns');
        continue;
      }
      final date = record.fields[0].trim();
      final description = record.fields[1].trim();
      final amount = record.fields[2].trim();
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) || !_validDate(date)) {
        errors.add('Row ${record.line}: invalid date');
        valid = false;
      }
      if (description.isEmpty || description.length > 100) {
        errors.add('Row ${record.line}: invalid description');
        valid = false;
      }
      final paise = DemoTransaction.parseAmountPaise(amount);
      if (paise == null) {
        errors.add('Row ${record.line}: invalid amount');
        valid = false;
      }
      if (valid && paise != null) {
        rows.add(
          CsvImportRow(
            date: date,
            description: description,
            amountPaise: paise,
          ),
        );
      }
    }
    if (rows.length > 1000) {
      return CsvParseResult(
        rows: [],
        errors: ['File exceeds 1000 transactions'],
      );
    }
    return CsvParseResult(rows: rows, errors: errors);
  }

  static bool _validDate(String date) {
    final parsed = DateTime.tryParse('${date}T00:00:00');
    return parsed != null &&
        parsed.year.toString().padLeft(4, '0') == date.substring(0, 4) &&
        parsed.month.toString().padLeft(2, '0') == date.substring(5, 7) &&
        parsed.day.toString().padLeft(2, '0') == date.substring(8, 10);
  }

  static List<_CsvRecord> _parseRecords(String text) {
    final records = <_CsvRecord>[];
    final fields = <String>[];
    var field = StringBuffer();
    var quoted = false;
    var line = 1;
    var recordLine = 1;

    for (var index = 0; index < text.length; index++) {
      final character = text[index];
      if (character == '"' && quoted) {
        if (index + 1 < text.length && text[index + 1] == '"') {
          field.write('"');
          index++;
        } else {
          quoted = false;
        }
      } else if (character == '"' && !quoted && field.isEmpty) {
        quoted = true;
      } else if (character == ',' && !quoted) {
        fields.add(field.toString());
        field = StringBuffer();
      } else if (character == '\n' && !quoted) {
        fields.add(field.toString());
        records.add(_CsvRecord(recordLine, List<String>.from(fields)));
        fields.clear();
        field = StringBuffer();
        line++;
        recordLine = line;
      } else {
        field.write(character);
      }
    }
    if (quoted) return records;
    if (field.isNotEmpty || fields.isNotEmpty) {
      fields.add(field.toString());
      records.add(_CsvRecord(recordLine, List<String>.from(fields)));
    }
    return records;
  }
}

class _CsvRecord {
  const _CsvRecord(this.line, this.fields);

  final int line;
  final List<String> fields;
}

class CsvReviewDialog extends StatefulWidget {
  const CsvReviewDialog({super.key, required this.result});

  final CsvParseResult result;

  @override
  State<CsvReviewDialog> createState() => _CsvReviewDialogState();
}

class _CsvReviewDialogState extends State<CsvReviewDialog> {
  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    return AlertDialog(
      title: const Text('Review CSV import'),
      content: SizedBox(
        width: 420,
        child: result.errors.isNotEmpty
            ? ListView(
                shrinkWrap: true,
                children: [
                  const Text(
                    'Correct or replace the file. Invalid rows were not imported.',
                  ),
                  const SizedBox(height: 8),
                  ...result.errors.map((error) => Text(error)),
                ],
              )
            : ListView(
                shrinkWrap: true,
                children: result.rows.map((row) {
                  return CheckboxListTile(
                    value: row.included,
                    onChanged: (value) {
                      setState(() => row.included = value ?? false);
                    },
                    title: Text(row.description),
                    subtitle: Text(
                      '${row.date} · ${row.category} · ${row.priority}',
                    ),
                  );
                }).toList(),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        if (result.errors.isEmpty)
          FilledButton(
            onPressed: () {
              Navigator.pop(
                context,
                result.rows.where((row) => row.included).toList(),
              );
            },
            child: const Text('Add selected'),
          ),
      ],
    );
  }
}

class ManualActivityPage extends StatefulWidget {
  const ManualActivityPage({super.key});

  @override
  State<ManualActivityPage> createState() => _ManualActivityPageState();
}

class _ManualActivityPageState extends State<ManualActivityPage> {
  final transactions = <DemoTransaction>[];
  final repository = LocalTransactionRepository();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<DemoTransaction> stored = [];
    try {
      stored = await repository.readAll();
    } catch (_) {
      stored = [];
    }
    if (!mounted) return;
    setState(() {
      transactions
        ..clear()
        ..addAll(stored);
    });
  }

  Future<void> _addTransaction() async {
    final result = await showDialog<DemoTransaction>(
      context: context,
      builder: (context) => const TransactionDialog(),
    );
    if (result == null) return;
    setState(() => transactions.insert(0, result));
    await repository.writeAll(transactions);
  }

  Future<void> _editTransaction(int index) async {
    final result = await showDialog<DemoTransaction>(
      context: context,
      builder: (context) => TransactionDialog(initial: transactions[index]),
    );
    if (result == null) return;
    setState(() => transactions[index] = result);
    await repository.writeAll(transactions);
  }

  Future<void> _deleteTransaction(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete expense?'),
        content: Text(
          'Delete "${transactions[index].description}" from this installation?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => transactions.removeAt(index));
    await repository.writeAll(transactions);
  }

  Future<void> _importCsv() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['csv'],
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();

    final result = CsvImportParser.parse(bytes);
    if (!mounted) return;
    final imported = await showDialog<List<CsvImportRow>>(
      context: context,
      builder: (context) => CsvReviewDialog(result: result),
    );
    if (imported == null || imported.isEmpty) return;

    setState(() {
      transactions.insertAll(
        0,
        imported.map(
          (row) => DemoTransaction(
            description: row.description,
            amountPaise: row.amountPaise,
            category: row.category,
            priority: row.priority,
          ),
        ),
      );
    });
    await repository.writeAll(transactions);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Your transactions',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'Fictional manual entries. Amounts use exact minor units.',
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _importCsv,
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Import local CSV'),
          ),
          const SizedBox(height: 16),
          const TransactionCard(),
          if (transactions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              child: Column(
                children: transactions
                    .map(
                      (transaction) => ListTile(
                        leading: const Icon(Icons.receipt_long_outlined),
                        title: Text(transaction.description),
                        subtitle: Text(
                          '${transaction.category} · ${transaction.priority}',
                        ),
                        trailing: Text(transaction.amountText),
                        onTap: () async {
                          final index = transactions.indexOf(transaction);
                          await _editTransaction(index);
                        },
                        onLongPress: () async {
                          final index = transactions.indexOf(transaction);
                          await _deleteTransaction(index);
                        },
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addTransaction,
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
    );
  }
}

class TransactionDialog extends StatefulWidget {
  const TransactionDialog({super.key, this.initial});

  final DemoTransaction? initial;

  @override
  State<TransactionDialog> createState() => _TransactionDialogState();
}

class _TransactionDialogState extends State<TransactionDialog> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController descriptionController;
  late final TextEditingController amountController;
  late String category;
  late String priority;

  @override
  void initState() {
    super.initState();
    descriptionController = TextEditingController(
      text: widget.initial?.description,
    );
    final initialAmount = widget.initial?.amountPaise;
    amountController = TextEditingController(
      text: initialAmount == null
          ? ''
          : '${initialAmount ~/ 100}.${(initialAmount % 100).toString().padLeft(2, '0')}',
    );
    category = widget.initial?.category ?? 'Other';
    priority = widget.initial?.priority ?? 'Need';
  }

  @override
  void dispose() {
    descriptionController.dispose();
    amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.initial == null
            ? 'Add fictional expense'
            : 'Edit fictional expense',
      ),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const Key('transaction-description'),
              controller: descriptionController,
              decoration: const InputDecoration(labelText: 'Description'),
              validator: (value) {
                final normalized = (value ?? '').trim();
                if (normalized.isEmpty) return 'Enter a fictional description';
                if (normalized.length > 100) {
                  return 'Use 100 characters or fewer';
                }
                return null;
              },
            ),
            TextFormField(
              key: const Key('transaction-amount'),
              controller: amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Amount (INR)',
                hintText: '125.50',
              ),
              validator: (value) {
                if (DemoTransaction.parseAmountPaise(value) == null) {
                  return 'Enter 0.01 to 1000000.00';
                }
                return null;
              },
            ),
            DropdownButtonFormField<String>(
              initialValue: category,
              decoration: const InputDecoration(labelText: 'Category'),
              items:
                  const [
                        'Groceries',
                        'Housing',
                        'Utilities',
                        'Transport',
                        'Dining',
                        'Health',
                        'Education',
                        'Entertainment',
                        'Other',
                      ]
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(),
              onChanged: (value) {
                if (value != null) setState(() => category = value);
              },
            ),
            DropdownButtonFormField<String>(
              initialValue: priority,
              decoration: const InputDecoration(labelText: 'Priority'),
              items: const ['Need', 'Want', 'Unclassified']
                  .map(
                    (value) =>
                        DropdownMenuItem(value: value, child: Text(value)),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => priority = value);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              DemoTransaction(
                description: descriptionController.text.trim(),
                amountPaise: DemoTransaction.parseAmountPaise(
                  amountController.text,
                )!,
                category: category,
                priority: priority,
              ),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class PlanPage extends StatelessWidget {
  const PlanPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Your spending plan',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        const Text(
          'Budgets and personalized insights are not implemented yet.',
        ),
      ],
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const LocalProfilePage();
  }
}

class DemoProfile {
  const DemoProfile({required this.email, required this.phone});

  final String email;
  final String phone;

  Map<String, String> toJson() => {'email': email, 'phone': phone};

  factory DemoProfile.fromJson(Map<String, dynamic> json) {
    return DemoProfile(
      email: json['email'] as String,
      phone: json['phone'] as String,
    );
  }

  static String? validateEmail(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    if (!normalized.endsWith('@example.com')) {
      return 'Use a reserved fictional address ending in @example.com';
    }
    if (!RegExp(r'^[a-z0-9._%+-]+@example\.com$').hasMatch(normalized)) {
      return 'Enter a valid fictional example.com address';
    }
    return null;
  }

  static String? validatePhone(String? value) {
    final normalized = (value ?? '').trim();
    if (!RegExp(r'^(0000000000|1111111111)$').hasMatch(normalized)) {
      return 'Use 0000000000 or 1111111111 for this fictional demo';
    }
    return null;
  }
}

class LocalProfileRepository {
  LocalProfileRepository({FlutterSecureStorage? storage})
    : storage = storage ?? const FlutterSecureStorage();

  static const _profileKey = 'finadvisor_demo_profile';
  final FlutterSecureStorage storage;

  Future<DemoProfile?> read() async {
    final stored = await storage.read(key: _profileKey);
    if (stored == null) return null;
    return DemoProfile.fromJson(jsonDecode(stored) as Map<String, dynamic>);
  }

  Future<void> write(DemoProfile profile) async {
    await storage.write(key: _profileKey, value: jsonEncode(profile.toJson()));
  }

  Future<void> delete() async {
    await storage.delete(key: _profileKey);
  }
}

class LocalProfilePage extends StatefulWidget {
  const LocalProfilePage({super.key});

  @override
  State<LocalProfilePage> createState() => _LocalProfilePageState();
}

class _LocalProfilePageState extends State<LocalProfilePage> {
  final repository = LocalProfileRepository();
  final auth = LocalAuthentication();
  DemoProfile? profile;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    DemoProfile? stored;
    try {
      stored = await repository.read();
    } catch (_) {
      stored = null;
    }
    if (!mounted) return;
    setState(() {
      profile = stored;
      loading = false;
    });
  }

  Future<void> _editProfile() async {
    final result = await showDialog<DemoProfile>(
      context: context,
      builder: (context) => ProfileDialog(initial: profile),
    );
    if (result == null) return;
    await repository.write(result);
    if (!mounted) return;
    setState(() => profile = result);
  }

  Future<void> _deleteProfile() async {
    if (profile == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete local profile?'),
        content: const Text(
          'This deletes the app-owned profile on this installation. '
          'It cannot be recovered.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    var authenticated = false;
    try {
      final supported = await auth.isDeviceSupported();
      if (supported) {
        authenticated = await auth.authenticate(
          localizedReason: 'Confirm deletion of your local FinAdvisor profile',
        );
      } else {
        authenticated = true;
      }
    } catch (_) {
      authenticated = false;
    }

    if (!authenticated || !mounted) return;
    await repository.delete();
    await LocalTransactionRepository().deleteAll();
    if (!mounted) return;
    setState(() => profile = null);
  }

  Future<void> _testDeviceAuthentication() async {
    var message = 'Device authentication is unavailable';
    try {
      final supported = await auth.isDeviceSupported();
      if (supported) {
        final authenticated = await auth.authenticate(
          localizedReason: 'Verify access to your local profile',
        );
        message = authenticated
            ? 'Device authentication succeeded'
            : 'Device authentication was not confirmed';
      }
    } catch (_) {
      message = 'Device authentication could not be started';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Your profile', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        const Text(
          'Create one local fictional profile. Contact details remain on '
          'this device and are not verified or used for sign-in or recovery.',
        ),
        const SizedBox(height: 16),
        Card(
          child: profile == null
              ? const ListTile(
                  leading: Icon(Icons.person_outline),
                  title: Text('No local profile'),
                  subtitle: Text('No personal data is stored'),
                )
              : ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Local fictional profile'),
                  subtitle: Text('${profile!.email}\n${profile!.phone}'),
                ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _editProfile,
          child: Text(
            profile == null ? 'Register local profile' : 'Edit profile',
          ),
        ),
        if (profile != null) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _deleteProfile,
            child: const Text('Delete local profile'),
          ),
        ],
        const SizedBox(height: 8),
        TextButton(
          onPressed: _testDeviceAuthentication,
          child: const Text('Test device authentication'),
        ),
      ],
    );
  }
}

class ProfileDialog extends StatefulWidget {
  const ProfileDialog({super.key, this.initial});

  final DemoProfile? initial;

  @override
  State<ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<ProfileDialog> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController emailController;
  late final TextEditingController phoneController;

  @override
  void initState() {
    super.initState();
    emailController = TextEditingController(
      text: widget.initial?.email ?? 'alex@example.com',
    );
    phoneController = TextEditingController(
      text: widget.initial?.phone ?? '0000000000',
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? 'Register locally' : 'Edit profile'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const Key('profile-email'),
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Fictional email'),
              validator: DemoProfile.validateEmail,
            ),
            TextFormField(
              key: const Key('profile-phone'),
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Fictional phone'),
              validator: DemoProfile.validatePhone,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              DemoProfile(
                email: emailController.text.trim().toLowerCase(),
                phone: phoneController.text.trim(),
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
