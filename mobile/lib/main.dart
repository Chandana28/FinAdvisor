import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:local_auth/local_auth.dart';

export 'models.dart';
export 'repositories.dart';

import 'models.dart';
import 'repositories.dart';

void main() => runApp(const FinAdvisorApp(checkAppLock: true));

class FinAdvisorScope extends InheritedNotifier<MvpController> {
  const FinAdvisorScope({
    super.key,
    required MvpController controller,
    required super.child,
  }) : super(notifier: controller);

  static MvpController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<FinAdvisorScope>();
    assert(scope != null, 'FinAdvisorScope is required');
    return scope!.notifier!;
  }
}

class FinAdvisorApp extends StatefulWidget {
  const FinAdvisorApp({
    super.key,
    this.checkAppLock = false,
    this.controller,
    this.profileRepository,
  });

  final bool checkAppLock;
  final MvpController? controller;
  final LocalProfileRepository? profileRepository;

  @override
  State<FinAdvisorApp> createState() => _FinAdvisorAppState();
}

class _FinAdvisorAppState extends State<FinAdvisorApp>
    with WidgetsBindingObserver {
  late final MvpController controller;
  late final LocalProfileRepository profileRepository;
  final auth = LocalAuthentication();
  bool _checking = true;
  bool _locked = false;
  bool _storageError = false;

  @override
  void initState() {
    super.initState();
    controller = widget.controller ?? MvpController();
    profileRepository = widget.profileRepository ?? LocalProfileRepository();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.controller == null) controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.checkAppLock) {
      profileRepository
          .isLockEnabled()
          .then((enabled) {
            if (!mounted || !enabled) return;
            setState(() => _locked = true);
          })
          .catchError((Object error) {
            if (!mounted) return;
            setState(() {
              _storageError = true;
              _checking = false;
            });
          });
    }
  }

  Future<void> _start() async {
    setState(() {
      _checking = true;
      _storageError = false;
    });
    try {
      await controller.load();
      await profileRepository.read();
      final enabled = await profileRepository.isLockEnabled();
      if (!mounted) return;
      setState(() {
        _locked = widget.checkAppLock && enabled;
        _checking = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _storageError = true;
        _checking = false;
      });
    }
  }

  Future<void> unlock() async {
    var authenticated = false;
    try {
      authenticated = await auth.authenticate(
        localizedReason: 'Unlock your local FinAdvisor data',
        biometricOnly: false,
        sensitiveTransaction: true,
      );
    } catch (_) {
      authenticated = false;
    }
    if (!mounted) return;
    setState(() => _locked = !authenticated);
  }

  @override
  Widget build(BuildContext context) {
    return FinAdvisorScope(
      controller: controller,
      child: MaterialApp(
        title: 'FinAdvisor',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xff285a46),
            surface: const Color(0xfff8faf8),
          ),
          useMaterial3: true,
        ),
        home: _checking
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : _storageError
            ? Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Local data could not be opened. '
                          'Retry, and do not clear app data or uninstall.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _start,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : _locked
            ? Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_outline, size: 48),
                        const SizedBox(height: 16),
                        const Text(
                          'FinAdvisor is locked',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: unlock,
                          child: const Text('Unlock with device access'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : DemoHome(profileRepository: profileRepository),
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
  late final TextEditingController dateController;
  late String category;
  late String priority;
  late String type;

  @override
  void initState() {
    super.initState();
    descriptionController = TextEditingController(
      text: widget.initial?.description,
    );
    final amount = widget.initial?.amountPaise;
    amountController = TextEditingController(
      text: amount == null
          ? ''
          : '${amount ~/ 100}.${(amount % 100).toString().padLeft(2, '0')}',
    );
    dateController = TextEditingController(
      text:
          widget.initial?.date ??
          '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}',
    );
    category = widget.initial?.category ?? 'Other';
    priority = widget.initial?.priority ?? 'Unclassified';
    type = widget.initial?.type ?? 'Expense';
  }

  @override
  void dispose() {
    descriptionController.dispose();
    amountController.dispose();
    dateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.initial == null
            ? 'Add fictional transaction'
            : 'Edit fictional transaction',
      ),
      content: Form(
        key: formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: descriptionController,
                decoration: const InputDecoration(labelText: 'Description'),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.isEmpty) return 'Enter a description';
                  if (text.length > 100) return 'Use 100 characters or fewer';
                  return null;
                },
              ),
              TextFormField(
                controller: amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount (INR)',
                  hintText: '125.50',
                ),
                validator: (value) =>
                    DemoTransaction.parseAmountPaise(value) == null
                    ? 'Enter 0.01 to 1000000.00'
                    : null,
              ),
              TextFormField(
                controller: dateController,
                decoration: const InputDecoration(
                  labelText: 'Date (YYYY-MM-DD)',
                ),
                validator: (value) {
                  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value ?? '')) {
                    return 'Use YYYY-MM-DD';
                  }
                  return null;
                },
              ),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(
                  labelText: 'Transaction type',
                ),
                items: const ['Expense', 'Income', 'Transfer', 'Refund']
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => type = value);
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
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ),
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
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            final amount = DemoTransaction.parseAmountPaise(
              amountController.text,
            );
            if (amount == null) return;
            Navigator.pop(
              context,
              DemoTransaction(
                id:
                    widget.initial?.id ??
                    '${DateTime.now().microsecondsSinceEpoch}',
                description: descriptionController.text.trim(),
                amountPaise: amount,
                category: category,
                priority: priority,
                date: dateController.text.trim(),
                type: type,
                source: widget.initial?.source ?? 'Manual',
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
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
                      '${row.date} · ${row.category} · ${row.priority}${row.duplicate ? ' · Possible duplicate' : ''}',
                    ),
                    secondary: SizedBox(
                      width: 150,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DropdownButton<String>(
                            isDense: true,
                            value: row.category,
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
                                      (value) => DropdownMenuItem(
                                        value: value,
                                        child: Text(value),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => row.category = value);
                              }
                            },
                          ),
                          DropdownButton<String>(
                            isDense: true,
                            value: row.priority,
                            items: const ['Need', 'Want', 'Unclassified']
                                .map(
                                  (value) => DropdownMenuItem(
                                    value: value,
                                    child: Text(value),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => row.priority = value);
                              }
                            },
                          ),
                        ],
                      ),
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
            onPressed: () => Navigator.pop(
              context,
              result.rows.where((row) => row.included).toList(),
            ),
            child: const Text('Add selected'),
          ),
      ],
    );
  }
}

class PlanPage extends StatefulWidget {
  const PlanPage({super.key});

  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> {
  Future<void> setBudget(MvpController controller, String category) async {
    final controllerText = TextEditingController(
      text: controller.budgets[category] == null
          ? ''
          : (controller.budgets[category]! ~/ 100).toString(),
    );
    final amount = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('$category budget'),
        content: TextField(
          controller: controllerText,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Monthly budget (INR)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controllerText.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (amount == null) return;
    final paise = DemoTransaction.parseAmountPaise(amount);
    if (paise == null) return;
    await controller.setBudget(category, paise);
  }

  @override
  Widget build(BuildContext context) {
    final controller = FinAdvisorScope.of(context);
    const categories = [
      'Groceries',
      'Housing',
      'Utilities',
      'Transport',
      'Dining',
      'Health',
      'Education',
      'Entertainment',
      'Other',
    ];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Your spending plan',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Set monthly budgets and review transparent local observations.',
        ),
        const SizedBox(height: 16),
        for (final category in categories)
          Card(
            child: ListTile(
              title: Text(category),
              subtitle: Text(
                controller.budgets[category] == null
                    ? 'No budget set'
                    : '${formatPaise(controller.expenseForCategory(category))} spent of ${formatPaise(controller.budgets[category]!)}',
              ),
              trailing: TextButton(
                onPressed: () => setBudget(controller, category),
                child: const Text('Set'),
              ),
            ),
          ),
        const SizedBox(height: 12),
        Text('Local insights', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        for (final category in categories)
          if (controller.budgets[category] != null &&
              controller.expenseForCategory(category) >
                  controller.budgets[category]!)
            Card(
              child: ListTile(
                leading: const Icon(Icons.insights_outlined),
                title: Text('$category spending exceeded its budget'),
                subtitle: Text(
                  '${formatPaise(controller.expenseForCategory(category))} spent; '
                  '${formatPaise(controller.budgets[category]!)} monthly budget.',
                ),
              ),
            ),
      ],
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.profileRepository});

  final LocalProfileRepository profileRepository;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final LocalProfileRepository profileRepository;
  final auth = LocalAuthentication();
  DemoProfile? profile;
  bool lockEnabled = false;
  bool loading = true;
  bool loadFailed = false;

  @override
  void initState() {
    super.initState();
    profileRepository = widget.profileRepository;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      loadFailed = false;
    });
    try {
      final stored = await profileRepository.read();
      final lock = await profileRepository.isLockEnabled();
      if (!mounted) return;
      setState(() {
        profile = stored;
        lockEnabled = lock;
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        loading = false;
        loadFailed = true;
      });
    }
  }

  Future<void> editProfile() async {
    final result = await showDialog<DemoProfile>(
      context: context,
      builder: (_) => ProfileDialog(initial: profile),
    );
    if (result == null) return;
    await profileRepository.write(result);
    if (!mounted) return;
    setState(() => profile = result);
  }

  Future<void> toggleLock(bool enabled) async {
    if (enabled) {
      var authenticated = false;
      try {
        authenticated = await auth.authenticate(
          localizedReason: 'Confirm device access for FinAdvisor app lock',
        );
      } catch (_) {
        authenticated = false;
      }
      if (!authenticated) return;
    }
    await profileRepository.setLockEnabled(enabled);
    if (!mounted) return;
    setState(() => lockEnabled = enabled);
  }

  Future<void> deleteAll(MvpController controller) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete all local data?'),
        content: const Text(
          'This permanently deletes the profile, transactions, budgets, '
          'imports, and app-lock setting stored by this installation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    var authenticated = false;
    try {
      authenticated = await auth.authenticate(
        localizedReason: 'Confirm deletion of all local FinAdvisor data',
      );
    } catch (_) {
      authenticated = false;
    }
    if (!authenticated) return;

    await profileRepository.delete();
    await profileRepository.setLockEnabled(false);
    await controller.deleteAllData();
    if (!mounted) return;
    setState(() {
      profile = null;
      lockEnabled = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = FinAdvisorScope.of(context);
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Local profile could not be opened.'),
            FilledButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Your profile', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        const Text(
          'One fictional local profile. Contact details are unverified and '
          'are not used for sign-in or recovery.',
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
          onPressed: editProfile,
          child: Text(profile == null ? 'Register locally' : 'Edit profile'),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          value: lockEnabled,
          onChanged: toggleLock,
          title: const Text('Device app lock'),
          subtitle: const Text(
            'Uses biometrics or device credentials when supported.',
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => deleteAll(controller),
          style: OutlinedButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: const Text('Delete all local data'),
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
              controller: emailController,
              decoration: const InputDecoration(labelText: 'Fictional email'),
              validator: DemoProfile.validateEmail,
            ),
            TextFormField(
              controller: phoneController,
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

class DemoHome extends StatefulWidget {
  const DemoHome({super.key, required this.profileRepository});

  final LocalProfileRepository profileRepository;

  @override
  State<DemoHome> createState() => _DemoHomeState();
}

class _DemoHomeState extends State<DemoHome> {
  int selectedPage = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const OverviewPage(),
      const ActivityPage(),
      const PlanPage(),
      ProfilePage(profileRepository: widget.profileRepository),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('finadvisor'),
        actions: const [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Center(child: Text('LOCAL MVP')),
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
              'Fictional data only. Stored locally. No network sync.',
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

String formatPaise(int paise) {
  final rupees = paise ~/ 100;
  final remainder = paise % 100;
  return '₹$rupees.${remainder.toString().padLeft(2, '0')}';
}

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = FinAdvisorScope.of(context);
    final theme = Theme.of(context);
    final expense = controller.totalExpensePaise;
    final need = controller.items
        .where((item) => item.priority == 'Need')
        .fold(0, (sum, item) => sum + item.amountPaise);
    final want = controller.items
        .where((item) => item.priority == 'Want')
        .fold(0, (sum, item) => sum + item.amountPaise);
    final income = controller.items
        .where((item) => item.type == 'Income')
        .fold(0, (sum, item) => sum + item.amountPaise);
    final net = income - expense;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('YOUR FINANCIAL OVERVIEW', style: theme.textTheme.labelSmall),
        const SizedBox(height: 8),
        Text('Good morning, Alex', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 6),
        const Text('A local view of your fictional spending.'),
        const SizedBox(height: 24),
        Card(
          color: const Color(0xff285a46),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total expenses',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 12),
                Text(
                  formatPaise(expense),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 18),
                Text('Net cash flow', style: theme.textTheme.titleLarge),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.account_balance_wallet_outlined),
                    title: const Text('Income minus expenses'),
                    trailing: Text(
                      '${net >= 0 ? '+' : '−'} ${formatPaise(net.abs())}',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Exact paise; local and fictional',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('Need / Want', style: theme.textTheme.titleLarge),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [const Text('Need'), Text(formatPaise(need))],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [const Text('Want'), Text(formatPaise(want))],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('Category breakdown', style: theme.textTheme.titleLarge),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children:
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
                  ].map((category) {
                    final amount = controller.expenseForCategory(category);
                    return amount == 0
                        ? const SizedBox.shrink()
                        : ListTile(
                            dense: true,
                            title: Text(category),
                            trailing: Text(formatPaise(amount)),
                          );
                  }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('Recent transactions', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        if (controller.items.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.receipt_long_outlined),
              title: Text('No transactions yet'),
              subtitle: Text('Add an expense or review a local CSV.'),
            ),
          )
        else
          Card(
            child: Column(
              children: controller.items
                  .take(5)
                  .map(
                    (item) => ListTile(
                      leading: const Icon(Icons.receipt_long_outlined),
                      title: Text(item.description),
                      subtitle: Text('${item.category} · ${item.priority}'),
                      trailing: Text(item.amountText),
                    ),
                  )
                  .toList(),
            ),
          ),
      ],
    );
  }
}

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  String search = '';
  String category = 'All';
  String priority = 'All';

  Future<void> addTransaction(MvpController controller) async {
    final result = await showDialog<DemoTransaction>(
      context: context,
      builder: (_) => const TransactionDialog(),
    );
    if (result == null) return;
    await controller.add(result);
  }

  Future<void> editTransaction(
    MvpController controller,
    DemoTransaction transaction,
  ) async {
    final result = await showDialog<DemoTransaction>(
      context: context,
      builder: (_) => TransactionDialog(initial: transaction),
    );
    if (result == null) return;
    await controller.replace(result);
  }

  Future<void> deleteTransaction(
    MvpController controller,
    DemoTransaction transaction,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete expense?'),
        content: Text('Delete "${transaction.description}"?'),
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
    if (confirmed == true) await controller.remove(transaction.id);
  }

  Future<void> importCsv(MvpController controller) async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['csv'],
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    final parsed = CsvImportParser.parse(bytes);
    for (final row in parsed.rows) {
      row.duplicate = controller.isDuplicate(row);
      row.category = MvpController.classifyCategory(row.description);
      row.priority = MvpController.classifyPriority(row.description);
      if (row.duplicate) row.included = false;
    }
    if (!mounted) return;
    final result = await showDialog<List<CsvImportRow>>(
      context: context,
      builder: (_) => CsvReviewDialog(
        result: CsvParseResult(rows: parsed.rows, errors: parsed.errors),
      ),
    );
    if (result == null || result.isEmpty) return;
    await controller.importRows(result);
  }

  @override
  Widget build(BuildContext context) {
    final controller = FinAdvisorScope.of(context);
    final categories = [
      'All',
      'Groceries',
      'Housing',
      'Utilities',
      'Transport',
      'Dining',
      'Health',
      'Education',
      'Entertainment',
      'Other',
    ];
    final filtered = controller.items.where((item) {
      final matchesSearch =
          search.isEmpty ||
          item.description.toLowerCase().contains(search.toLowerCase());
      final matchesCategory = category == 'All' || item.category == category;
      final matchesPriority = priority == 'All' || item.priority == priority;
      return matchesSearch && matchesCategory && matchesPriority;
    }).toList();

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
            'Search, filter, add, edit, delete, or review a local CSV.',
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: const InputDecoration(
              labelText: 'Search description',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (value) => setState(() => search = value),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              DropdownButton<String>(
                value: category,
                items: categories
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => category = value);
                },
              ),
              DropdownButton<String>(
                value: priority,
                items: const ['All', 'Need', 'Want', 'Unclassified']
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
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => importCsv(controller),
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Import local CSV'),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            const Card(child: ListTile(title: Text('No matching transactions')))
          else
            Card(
              child: Column(
                children: filtered
                    .map(
                      (item) => ListTile(
                        leading: const Icon(Icons.receipt_long_outlined),
                        title: Text(item.description),
                        subtitle: Text(
                          '${item.category} · ${item.priority} · ${item.source}',
                        ),
                        trailing: Text(item.amountText),
                        onTap: () => editTransaction(controller, item),
                        onLongPress: () => deleteTransaction(controller, item),
                      ),
                    )
                    .toList(),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => addTransaction(controller),
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
    );
  }
}
