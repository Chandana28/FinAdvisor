import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:local_auth/local_auth.dart';

export 'models.dart';
export 'repositories.dart';

import 'input_methods.dart';
import 'models.dart';
import 'repositories.dart';

const _navy = Color(0xff142d4e);
const _blue = Color(0xff2563eb);
const _white = Color(0xffffffff);
const _black = Color(0xff000000);
const _green = Color(0xff16a34a);
const _yellow = Color(0xfffacc15);
const _red = Color(0xffef4444);

class BudgetNotificationService {
  static const _channel = MethodChannel('truenorthspend/budget_notifications');

  static Future<bool> requestPermission() async =>
      await _channel.invokeMethod<bool>('requestPermission') ?? false;

  static Future<bool> showOverBudgetAlert() async =>
      await _channel.invokeMethod<bool>('showOverBudgetAlert') ?? false;
}

void main() =>
    runApp(const FinAdvisorApp(checkAppLock: true, enableFirstTimeGuide: true));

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

Future<bool> _runDataChange(
  BuildContext context,
  Future<void> Function() change,
) async {
  try {
    await change();
    return true;
  } catch (_) {
    if (!context.mounted) return false;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text(
          'Could not save. Reload local data and check the result.',
        ),
      ),
    );
    return false;
  }
}

class FinAdvisorApp extends StatefulWidget {
  const FinAdvisorApp({
    super.key,
    this.checkAppLock = false,
    this.enableFirstTimeGuide = false,
    this.controller,
    this.profileRepository,
    this.authenticate,
  });

  final bool checkAppLock;
  final bool enableFirstTimeGuide;
  final MvpController? controller;
  final LocalProfileRepository? profileRepository;
  final Future<bool> Function()? authenticate;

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
  bool _deletionPending = false;
  bool _lockEnabled = false;
  bool _authenticating = false;
  bool _backgroundedDuringAuth = false;
  bool _profileWriteFailed = false;
  String _displayName = '';
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  Set<String> _knownOverBudgetCategories = {};
  bool _budgetStatusInitialized = false;

  @override
  void initState() {
    super.initState();
    controller =
        widget.controller ??
        MvpController(deleteAttachments: LocalAudioInput.deleteAll);
    profileRepository = widget.profileRepository ?? LocalProfileRepository();
    controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.removeListener(_onControllerChanged);
    if (widget.controller == null) controller.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final currentOverBudget = controller.overBudgetCategories().toSet();
    final newlyOverBudget = _budgetStatusInitialized
        ? currentOverBudget.difference(_knownOverBudgetCategories)
        : <String>{};
    _knownOverBudgetCategories = currentOverBudget;
    setState(() {
      if (controller.writeFailed) {
        _storageError = true;
        _checking = false;
      }
    });
    if (newlyOverBudget.isNotEmpty &&
        controller.budgetNotificationsEnabled &&
        !controller.writeFailed) {
      unawaited(_showBudgetNotification());
    }
  }

  Future<void> _showBudgetNotification() async {
    try {
      final shown = await BudgetNotificationService.showOverBudgetAlert();
      if (!shown) {
        _messengerKey.currentState?.showSnackBar(
          const SnackBar(
            content: Text(
              'Allow notifications in device settings to receive budget alerts. In-app warnings remain available.',
            ),
          ),
        );
      }
    } on PlatformException {
      _messengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text(
            'Could not show the local alert. In-app budget warnings remain available.',
          ),
        ),
      );
    } on MissingPluginException {
      _messengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text(
            'Local alerts are unavailable on this device. In-app budget warnings remain available.',
          ),
        ),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.checkAppLock || !_lockEnabled) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      if (_authenticating &&
          (state == AppLifecycleState.hidden ||
              state == AppLifecycleState.paused ||
              state == AppLifecycleState.detached)) {
        _backgroundedDuringAuth = true;
      }
      if (mounted) setState(() => _locked = true);
    }
  }

  void _onLockChanged(bool enabled) {
    if (!mounted) return;
    setState(() {
      _lockEnabled = enabled;
      if (!enabled) {
        _locked = false;
      } else {
        final state = WidgetsBinding.instance.lifecycleState;
        if (state != null && state != AppLifecycleState.resumed) _locked = true;
      }
    });
  }

  void _onProfileWriteFailed() {
    if (!mounted) return;
    setState(() {
      _profileWriteFailed = true;
      _storageError = true;
    });
  }

  void _onDisplayNameChanged(String name) {
    if (!mounted) return;
    setState(() => _displayName = name);
  }

  Future<void> _start() async {
    setState(() {
      _checking = true;
      _storageError = false;
      _profileWriteFailed = false;
    });
    _budgetStatusInitialized = false;
    try {
      final pending = await profileRepository.deletionPending();
      if (pending) {
        if (!mounted) return;
        setState(() {
          _deletionPending = true;
          _checking = false;
        });
        return;
      }
      await controller.load();
      _knownOverBudgetCategories = controller.overBudgetCategories().toSet();
      _budgetStatusInitialized = true;
      final profile = await profileRepository.read();
      final enabled = await profileRepository.isLockEnabled();
      if (!mounted) return;
      setState(() {
        _deletionPending = false;
        _lockEnabled = enabled;
        _locked = widget.checkAppLock && enabled;
        _displayName = profile?.name ?? '';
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

  Future<void> _resumeDeletion() async {
    setState(() => _checking = true);
    try {
      await controller.resumeDeletion(profileRepository);
      if (mounted) await _start();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _storageError = true;
        _checking = false;
      });
    }
  }

  Future<void> unlock() async {
    if (_authenticating) return;
    var authenticated = false;
    _authenticating = true;
    _backgroundedDuringAuth = false;
    try {
      authenticated =
          await (widget.authenticate?.call() ??
              auth.authenticate(
                localizedReason: 'Unlock your local TrueNorthSpend data',
                biometricOnly: false,
                sensitiveTransaction: true,
              ));
    } catch (_) {
      authenticated = false;
    }
    _authenticating = false;
    if (!mounted) return;
    setState(() => _locked = !authenticated || _backgroundedDuringAuth);
  }

  @override
  Widget build(BuildContext context) {
    final Widget? blockingScreen = _checking || controller.deleting
        ? const Scaffold(body: Center(child: CircularProgressIndicator()))
        : _storageError
        ? Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      controller.writeFailed || _profileWriteFailed
                          ? 'The change could not be confirmed. It may or may not have been saved. '
                                'Retry to reload and check your data. Do not clear app data or uninstall.'
                          : 'Local data could not be opened. '
                                'Retry, and do not clear app data or uninstall.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _start, child: const Text('Retry')),
                  ],
                ),
              ),
            ),
          )
        : _deletionPending
        ? Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'An earlier deletion was interrupted. '
                      'Resume deletion to remove the remaining local data.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _resumeDeletion,
                      child: const Text('Resume deletion'),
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
                      'TrueNorthSpend is locked',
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
        : null;
    return FinAdvisorScope(
      controller: controller,
      child: MaterialApp(
        scaffoldMessengerKey: _messengerKey,
        title: 'TrueNorthSpend',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          scaffoldBackgroundColor: _black,
          appBarTheme: const AppBarTheme(
            backgroundColor: _navy,
            foregroundColor: _white,
            surfaceTintColor: Colors.transparent,
          ),
          cardTheme: const CardThemeData(
            color: _navy,
            surfaceTintColor: Colors.transparent,
          ),
          colorScheme:
              ColorScheme.fromSeed(
                seedColor: _blue,
                brightness: Brightness.dark,
                surface: _navy,
              ).copyWith(
                primary: _blue,
                onPrimary: _white,
                secondary: _blue,
                onSecondary: _white,
                tertiary: _white,
                onTertiary: _navy,
                surface: _navy,
                onSurface: _white,
              ),
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            backgroundColor: _blue,
            foregroundColor: Colors.white,
          ),
          useMaterial3: true,
        ),
        home: DemoHome(
          profileRepository: profileRepository,
          onLockChanged: _onLockChanged,
          onProfileWriteFailed: _onProfileWriteFailed,
          onDisplayNameChanged: _onDisplayNameChanged,
          displayName: _displayName,
          enableFirstTimeGuide: widget.enableFirstTimeGuide,
          authenticate: widget.authenticate,
        ),
        builder: (context, child) => Stack(
          fit: StackFit.expand,
          children: [
            Offstage(
              offstage: blockingScreen != null,
              child: child ?? const SizedBox.shrink(),
            ),
            ?blockingScreen,
          ],
        ),
      ),
    );
  }
}

class TransactionDialog extends StatefulWidget {
  const TransactionDialog({
    super.key,
    this.initial,
    this.categories = defaultTransactionCategories,
  });

  final DemoTransaction? initial;
  final List<String> categories;

  @override
  State<TransactionDialog> createState() => _TransactionDialogState();
}

class _TransactionDialogState extends State<TransactionDialog> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController descriptionController;
  late final TextEditingController amountController;
  late final TextEditingController dateController;
  late List<DemoAttachment> attachments;
  final List<String> createdAttachmentIds = [];
  late String category;
  late String priority;
  late String type;
  late String accountType;
  late String transferDirection;
  bool recording = false;
  bool processingInput = false;
  bool transcribing = false;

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
    accountType = widget.initial?.accountType ?? 'Unassigned';
    transferDirection = widget.initial?.transferDirection ?? 'Unspecified';
    attachments = List<DemoAttachment>.of(
      widget.initial?.attachments ?? const [],
    );
  }

  @override
  void dispose() {
    descriptionController.dispose();
    amountController.dispose();
    dateController.dispose();
    super.dispose();
  }

  void _showInputError(Object error) {
    if (!mounted) return;
    final message = switch (error) {
      PlatformException(:final message, :final code) =>
        message ?? 'Device input failed ($code).',
      FormatException(:final message) => message,
      _ => 'The input could not be processed locally.',
    };
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _selectTransactionDate() async {
    final selectedDate =
        DateTime.tryParse(dateController.text) ?? DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (pickedDate == null || !mounted) return;
    dateController.text =
        '${pickedDate.year.toString().padLeft(4, '0')}-'
        '${pickedDate.month.toString().padLeft(2, '0')}-'
        '${pickedDate.day.toString().padLeft(2, '0')}';
  }

  Future<void> _dictateTransaction() async {
    setState(() {
      processingInput = true;
      transcribing = true;
    });
    try {
      final draft = VoiceTransactionDraft.parse(
        await LocalAudioInput.transcribe(),
      );
      if (!mounted) return;
      descriptionController.text = draft.description;
      if (draft.amount != null) amountController.text = draft.amount!;
      if (draft.date != null) dateController.text = draft.date!;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Check the dictated fields before saving.'),
        ),
      );
    } catch (error) {
      if (error is! PlatformException || error.code != 'cancelled') {
        _showInputError(error);
      }
    } finally {
      if (mounted) {
        setState(() {
          processingInput = false;
          transcribing = false;
        });
      }
    }
  }

  Future<void> _toggleVoiceNote() async {
    setState(() => processingInput = true);
    try {
      if (recording) {
        final id = await LocalAudioInput.stopRecording();
        if (!mounted) {
          await LocalAudioInput.delete(id);
          return;
        }
        setState(() {
          recording = false;
          createdAttachmentIds.add(id);
          attachments.add(
            DemoAttachment(id: id, kind: 'audio', name: 'Voice note'),
          );
        });
      } else {
        await LocalAudioInput.startRecording();
        if (mounted) setState(() => recording = true);
      }
    } catch (error) {
      if (error is PlatformException && error.code == 'not_recording') {
        if (mounted) setState(() => recording = false);
      }
      _showInputError(error);
    } finally {
      if (mounted) setState(() => processingInput = false);
    }
  }

  Future<void> _uploadReceipt() async {
    setState(() => processingInput = true);
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
      );
      if (picked == null) return;
      final isPdf = picked.name.toLowerCase().endsWith('.pdf');
      final maxBytes = (isPdf ? 50 : 10) * 1024 * 1024;
      final buffer = BytesBuilder(copy: false);
      await for (final chunk in picked.readAsByteStream()) {
        if (buffer.length + chunk.length > maxBytes) {
          throw FormatException(
            isPdf
                ? 'Receipt or invoice PDFs must be 50 MB or smaller.'
                : 'Receipt images must be 10 MB or smaller.',
          );
        }
        buffer.add(chunk);
      }
      final bytes = buffer.takeBytes();
      String recognizedText;
      try {
        recognizedText = await LocalReceiptOcr.recognize(bytes);
      } catch (error) {
        if (!mounted) return;
        final keepWithoutScan = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Receipt scan unavailable'),
            content: const Text(
              'Keep an encrypted local copy attached without extracted fields?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Attach locally'),
              ),
            ],
          ),
        );
        if (keepWithoutScan != true || !mounted) {
          _showInputError(error);
          return;
        }
        final id = await LocalAudioInput.storeAttachment(bytes, 'receipt');
        if (!mounted) {
          await LocalAudioInput.delete(id);
          return;
        }
        createdAttachmentIds.add(id);
        setState(
          () => attachments.add(
            DemoAttachment(id: id, kind: 'receipt', name: picked.name),
          ),
        );
        return;
      }
      final draft = ReceiptTransactionDraft.parse(recognizedText);
      if (!mounted) return;
      var keepCopy = false;
      final useFields = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Review receipt or bill scan'),
            content: SizedBox(
              width: 420,
              child: ListView(
                shrinkWrap: true,
                children: [
                  Text(
                    'Suggested description: ${draft.description.isEmpty ? 'not detected' : draft.description}',
                  ),
                  Text('Suggested amount: ${draft.amount ?? 'not detected'}'),
                  Text('Suggested date: ${draft.date ?? 'not detected'}'),
                  const SizedBox(height: 12),
                  const Text('Recognized text for checking:'),
                  const SizedBox(height: 6),
                  SelectableText(recognizedText),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: keepCopy,
                    onChanged: (value) =>
                        setDialogState(() => keepCopy = value ?? false),
                    title: const Text('Keep an encrypted local receipt copy'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Use suggestions'),
              ),
            ],
          ),
        ),
      );
      if (useFields != true || !mounted) return;
      DemoAttachment? attachment;
      if (keepCopy) {
        final id = await LocalAudioInput.storeAttachment(bytes, 'receipt');
        createdAttachmentIds.add(id);
        attachment = DemoAttachment(id: id, kind: 'receipt', name: picked.name);
      }
      if (!mounted) {
        if (attachment != null) await LocalAudioInput.delete(attachment.id);
        return;
      }
      setState(() {
        if (draft.description.isNotEmpty) {
          descriptionController.text = draft.description;
        }
        if (draft.amount != null) amountController.text = draft.amount!;
        if (draft.date != null) dateController.text = draft.date!;
        if (attachment != null) attachments.add(attachment);
      });
    } catch (error) {
      _showInputError(error);
    } finally {
      if (mounted) setState(() => processingInput = false);
    }
  }

  Future<void> _playVoiceNote(String id) async {
    try {
      await LocalAudioInput.play(id);
    } catch (error) {
      _showInputError(error);
    }
  }

  Future<void> _removeAttachment(DemoAttachment attachment) async {
    if (createdAttachmentIds.contains(attachment.id)) {
      try {
        await LocalAudioInput.delete(attachment.id);
        createdAttachmentIds.remove(attachment.id);
      } catch (error) {
        _showInputError(error);
        return;
      }
    }
    if (mounted) setState(() => attachments.remove(attachment));
  }

  Future<void> _cancel() async {
    try {
      if (transcribing) await LocalAudioInput.cancelTranscription();
      if (recording) {
        try {
          final id = await LocalAudioInput.stopRecording();
          await LocalAudioInput.delete(id);
        } on PlatformException catch (error) {
          if (error.code != 'not_recording') rethrow;
        }
        if (mounted) setState(() => recording = false);
      }
      for (final id in createdAttachmentIds) {
        await LocalAudioInput.delete(id);
      }
      createdAttachmentIds.clear();
      if (mounted) Navigator.pop(context);
    } catch (error) {
      _showInputError(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoryOptions = {...widget.categories, category}.toList();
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
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: processingInput ? null : _dictateTransaction,
                    icon: const Icon(Icons.mic_none),
                    label: const Text('Dictate fields'),
                  ),
                  OutlinedButton.icon(
                    onPressed: processingInput ? null : _toggleVoiceNote,
                    icon: Icon(recording ? Icons.stop : Icons.mic),
                    label: Text(
                      recording ? 'Stop voice note' : 'Record voice note',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: processingInput ? null : _uploadReceipt,
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: const Text('Scan receipt or bill'),
                  ),
                ],
              ),
              const Text(
                'Speech recognition and receipt/invoice scanning run on this '
                'device. A receipt or bill suggests one expense using its '
                'detected total; review and edit it before saving. Use local '
                'files only. PDFs are limited to 50 MB and 50 pages; images '
                'are limited to 10 MB.',
              ),
              ...attachments.map(
                (attachment) => ListTile(
                  dense: true,
                  leading: Icon(
                    attachment.kind == 'audio'
                        ? Icons.graphic_eq
                        : Icons.receipt_long_outlined,
                  ),
                  title: Text(
                    attachment.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (attachment.kind == 'audio')
                        IconButton(
                          tooltip: 'Play voice note',
                          onPressed: () => _playVoiceNote(attachment.id),
                          icon: const Icon(Icons.play_arrow),
                        ),
                      IconButton(
                        tooltip: 'Remove attachment',
                        onPressed: () => _removeAttachment(attachment),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
              ),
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
                enabled: widget.initial?.transferGroupId == null,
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
                enabled: widget.initial?.transferGroupId == null,
                readOnly: true,
                onTap: _selectTransactionDate,
                decoration: const InputDecoration(
                  labelText: 'Date (YYYY-MM-DD)',
                  suffixIcon: Icon(Icons.calendar_today),
                ),
                validator: (value) {
                  return DemoTransaction.isValidDate(value ?? '')
                      ? null
                      : 'Enter a valid date in YYYY-MM-DD format';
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
                onChanged: widget.initial?.transferGroupId == null
                    ? (value) {
                        if (value != null) setState(() => type = value);
                      }
                    : null,
              ),
              DropdownButtonFormField<String>(
                key: const ValueKey('transaction-account'),
                initialValue: accountType,
                decoration: const InputDecoration(labelText: 'Account'),
                items: const ['Unassigned', 'Cash', 'UPI']
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                validator: (value) => value == 'Cash' || value == 'UPI'
                    ? null
                    : 'Choose Cash or UPI',
                onChanged: widget.initial?.transferGroupId == null
                    ? (value) {
                        if (value != null) setState(() => accountType = value);
                      }
                    : null,
              ),
              if (type == 'Transfer') ...[
                DropdownButtonFormField<String>(
                  key: const ValueKey('transaction-transfer-direction'),
                  initialValue: transferDirection,
                  decoration: const InputDecoration(
                    labelText: 'Transfer direction',
                  ),
                  items: const ['Unspecified', 'Outgoing', 'Incoming']
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(),
                  validator: (value) =>
                      value == 'Outgoing' || value == 'Incoming'
                      ? null
                      : 'Choose incoming or outgoing',
                  onChanged: widget.initial?.transferGroupId == null
                      ? (value) {
                          if (value != null) {
                            setState(() => transferDirection = value);
                          }
                        }
                      : null,
                ),
                if (widget.initial?.transferGroupId != null)
                  const Text(
                    'Unlink this transfer before changing its amount, date, account, type, or direction.',
                  ),
              ],
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: categoryOptions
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
      ),
      actions: [
        TextButton(onPressed: _cancel, child: const Text('Cancel')),
        FilledButton(
          onPressed: recording || processingInput
              ? null
              : () {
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
                      accountType: accountType,
                      date: dateController.text.trim(),
                      type: type,
                      transferDirection: type == 'Transfer'
                          ? transferDirection
                          : 'Unspecified',
                      source: widget.initial?.source ?? 'Manual',
                      importId: widget.initial?.importId,
                      transferGroupId: widget.initial?.transferGroupId,
                      attachments: List<DemoAttachment>.unmodifiable(
                        attachments,
                      ),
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
  const CsvReviewDialog({
    super.key,
    required this.result,
    this.title = 'Review CSV import',
    this.categories = defaultTransactionCategories,
    this.onAmountChanged,
  });

  final CsvParseResult result;
  final String title;
  final List<String> categories;
  final ValueChanged<CsvImportRow>? onAmountChanged;

  @override
  State<CsvReviewDialog> createState() => _CsvReviewDialogState();
}

class _CsvReviewDialogState extends State<CsvReviewDialog> {
  final _formKey = GlobalKey<FormState>();
  String? validationError;

  void _confirmImport(List<CsvImportRow> rows) {
    final hasInvalidAmount = rows.any(
      (row) =>
          row.included &&
          DemoTransaction.parseAmountPaise(row.amountInput) == null,
    );
    if (hasInvalidAmount) {
      setState(() {
        validationError = 'Correct the highlighted amount before importing.';
      });
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    final included = rows.where((row) => row.included).toList();
    final hasUnassignedAccount = included.any(
      (row) => row.accountType != 'Cash' && row.accountType != 'UPI',
    );
    final hasUnspecifiedTransfer = included.any(
      (row) =>
          row.type == 'Transfer' &&
          row.transferDirection != 'Outgoing' &&
          row.transferDirection != 'Incoming',
    );
    if (hasUnassignedAccount || hasUnspecifiedTransfer) {
      setState(() {
        validationError = hasUnassignedAccount
            ? 'Choose Cash or UPI for each included row.'
            : 'Choose incoming or outgoing for each included transfer.';
      });
      return;
    }
    Navigator.pop(context, included);
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final categoryOptions = <String>{...widget.categories};
    categoryOptions.addAll(result.rows.map((row) => row.category));
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 420,
          height: MediaQuery.sizeOf(context).height * 0.42,
          child: result.errors.isNotEmpty
              ? ListView(
                  children: [
                    const Text(
                      'This file is invalid. No transactions were imported. '
                      'Correct or replace the file.',
                    ),
                    const SizedBox(height: 8),
                    ...result.errors.map((error) => Text(error)),
                    if (result.warnings.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      ...result.warnings.map((warning) => Text(warning)),
                    ],
                  ],
                )
              : ListView(
                  children: [
                    const Text(
                      'Check each amount and correct any PDF/CSV reading '
                      'errors before adding. Rows default to UPI, Expense, and '
                      'Unclassified. Transfers need an incoming/outgoing '
                      'direction; matching rows can be linked after import.',
                    ),
                    if (result.warnings.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Import notes:\n${result.warnings.join('\n')}',
                        ),
                      ),
                    if (validationError != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          validationError!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ...result.rows.indexed.map((entry) {
                      final index = entry.$1;
                      final row = entry.$2;
                      return Card(
                        child: Column(
                          children: [
                            CheckboxListTile(
                              value: row.included,
                              controlAffinity: ListTileControlAffinity.leading,
                              onChanged: (value) {
                                setState(() {
                                  row.included = value ?? false;
                                  validationError = null;
                                });
                              },
                              title: Text(row.description),
                              subtitle: Text(
                                '${formatPaise(row.amountPaise)} · ${row.date} · '
                                '${row.type} · '
                                '${row.duplicate ? 'Possible duplicate' : 'Review row'}',
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: TextFormField(
                                key: ValueKey('import-amount-$index'),
                                initialValue: row.amountInput,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Amount (INR)',
                                  helperText: 'Correct this value if the statement was read incorrectly.',
                                ),
                                validator: (value) {
                                  if (!row.included) return null;
                                  return DemoTransaction.parseAmountPaise(
                                            value,
                                          ) ==
                                          null
                                      ? 'Enter a positive amount up to ₹1,000,000 with at most two decimals.'
                                      : null;
                                },
                                onChanged: (value) {
                                  row.amountInput = value;
                                  final amount =
                                      DemoTransaction.parseAmountPaise(value);
                                  setState(() {
                                    validationError = null;
                                    if (amount != null) {
                                      row.amountPaise = amount;
                                      widget.onAmountChanged?.call(row);
                                    }
                                  });
                                },
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: Column(
                                children: [
                                  DropdownButton<String>(
                                    key: ValueKey('import-type-$index'),
                                    isDense: true,
                                    isExpanded: true,
                                    value: row.type,
                                    items:
                                        const ['Expense', 'Transfer', 'Refund']
                                            .map(
                                              (value) => DropdownMenuItem(
                                                value: value,
                                                child: Text(value),
                                              ),
                                            )
                                            .toList(),
                                    onChanged: (value) {
                                      if (value != null) {
                                        setState(() {
                                          row.type = value;
                                          if (value != 'Transfer') {
                                            row.transferDirection =
                                                'Unspecified';
                                          } else if (row.transferDirection !=
                                                  'Outgoing' &&
                                              row.transferDirection !=
                                                  'Incoming') {
                                            row.transferDirection =
                                                'Unspecified';
                                          }
                                          validationError = null;
                                        });
                                      }
                                    },
                                  ),
                                  DropdownButton<String>(
                                    isDense: true,
                                    isExpanded: true,
                                    value: row.category,
                                    items: categoryOptions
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
                                    isExpanded: true,
                                    value: row.priority,
                                    items:
                                        const ['Need', 'Want', 'Unclassified']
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
                                  DropdownButton<String>(
                                    key: ValueKey('import-account-$index'),
                                    isDense: true,
                                    isExpanded: true,
                                    value: row.accountType,
                                    items: const ['Unassigned', 'Cash', 'UPI']
                                        .map(
                                          (value) => DropdownMenuItem(
                                            value: value,
                                            child: Text(value),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (value) {
                                      if (value != null) {
                                        setState(() {
                                          row.accountType = value;
                                          validationError = null;
                                        });
                                      }
                                    },
                                  ),
                                  if (row.type == 'Transfer')
                                    DropdownButton<String>(
                                      key: ValueKey('import-direction-$index'),
                                      isDense: true,
                                      isExpanded: true,
                                      value: row.transferDirection,
                                      items:
                                          const [
                                                'Unspecified',
                                                'Outgoing',
                                                'Incoming',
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
                                          setState(() {
                                            row.transferDirection = value;
                                            validationError = null;
                                          });
                                        }
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        if (result.errors.isEmpty)
          FilledButton(
            onPressed: () => _confirmImport(result.rows),
            child: const Text('Add selected'),
          ),
      ],
    );
  }
}

class CsvColumnMappingDialog extends StatefulWidget {
  const CsvColumnMappingDialog({super.key, required this.headers});

  final List<String> headers;

  @override
  State<CsvColumnMappingDialog> createState() => _CsvColumnMappingDialogState();
}

class _CsvColumnMappingDialogState extends State<CsvColumnMappingDialog> {
  late int? dateColumn;
  late int? descriptionColumn;
  late int? amountColumn;
  late int? typeColumn;

  @override
  void initState() {
    super.initState();
    dateColumn = _suggestColumn({'date', 'transaction date'});
    descriptionColumn = _suggestColumn({
      'description',
      'narration',
      'merchant',
    });
    amountColumn = _suggestColumn({'amount'});
    typeColumn = _suggestColumn({'type', 'transaction type'});
  }

  int? _suggestColumn(Set<String> names) {
    for (var index = 0; index < widget.headers.length; index++) {
      if (names.contains(widget.headers[index].trim().toLowerCase())) {
        return index;
      }
    }
    return null;
  }

  Widget _columnDropdown({
    required String label,
    required int? value,
    required ValueChanged<int?> onChanged,
  }) {
    return DropdownButtonFormField<int>(
      isExpanded: true,
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: widget.headers.indexed
          .map(
            (entry) => DropdownMenuItem(
              value: entry.$1,
              child: Text(
                '${entry.$2.trim().isEmpty ? 'Unnamed' : entry.$2} '
                '(Column ${entry.$1 + 1})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }

  Widget _typeColumnDropdown() {
    return DropdownButtonFormField<int?>(
      isExpanded: true,
      initialValue: typeColumn,
      decoration: const InputDecoration(
        labelText: 'Transaction type (optional)',
      ),
      items: [
        const DropdownMenuItem<int?>(
          value: null,
          child: Text('Not present — use Expense'),
        ),
        ...widget.headers.indexed.map(
          (entry) => DropdownMenuItem<int?>(
            value: entry.$1,
            child: Text(
              '${entry.$2.trim().isEmpty ? 'Unnamed' : entry.$2} '
              '(Column ${entry.$1 + 1})',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: (value) => setState(() => typeColumn = value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final columns = [
      dateColumn,
      descriptionColumn,
      amountColumn,
      if (typeColumn != null) typeColumn,
    ];
    final canContinue =
        columns.every((column) => column != null) &&
        columns.toSet().length == columns.length;
    return AlertDialog(
      title: const Text('Map CSV columns'),
      content: SizedBox(
        width: 420,
        child: ListView(
          shrinkWrap: true,
          children: [
            const Text(
              'Choose date, description, and positive INR amount columns. '
              'Optionally map Expense, Transfer, or Refund; unknown types '
              'are rejected. Dates must use YYYY-MM-DD. Budgets are set in '
              'the app, not imported as transactions.',
            ),
            const SizedBox(height: 8),
            _columnDropdown(
              label: 'Date column',
              value: dateColumn,
              onChanged: (value) => setState(() => dateColumn = value),
            ),
            _columnDropdown(
              label: 'Description column',
              value: descriptionColumn,
              onChanged: (value) => setState(() => descriptionColumn = value),
            ),
            _columnDropdown(
              label: 'Amount column (INR)',
              value: amountColumn,
              onChanged: (value) => setState(() => amountColumn = value),
            ),
            _typeColumnDropdown(),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: canContinue
              ? () => Navigator.pop(
                  context,
                  CsvColumnMapping(
                    date: dateColumn!,
                    description: descriptionColumn!,
                    amount: amountColumn!,
                    type: typeColumn,
                  ),
                )
              : null,
          child: const Text('Continue to review'),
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
  Future<void> setBudgetNotifications(
    MvpController controller,
    bool enabled,
  ) async {
    if (enabled) {
      try {
        final granted = await BudgetNotificationService.requestPermission();
        if (!granted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Notification permission was not granted. In-app warnings remain available.',
                ),
              ),
            );
          }
          return;
        }
      } on PlatformException {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not request notification permission.'),
            ),
          );
        }
        return;
      } on MissingPluginException {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Local notifications are unavailable on this device.',
              ),
            ),
          );
        }
        return;
      }
    }
    if (!mounted) return;
    await _runDataChange(
      context,
      () => controller.setBudgetNotificationsEnabled(enabled),
    );
  }

  Future<void> manageCategories(MvpController controller) async {
    await showDialog<void>(
      context: context,
      builder: (_) => CategoryManagerDialog(controller: controller),
    );
  }

  Future<void> setBudget(MvpController controller, String category) async {
    final controllerText = TextEditingController(
      text: controller.budgets[category] == null
          ? ''
          : '${controller.budgets[category]! ~/ 100}.${(controller.budgets[category]! % 100).toString().padLeft(2, '0')}',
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
    if (!mounted) return;
    if (paise == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid budget from 0.01 to 1000000.00 INR.'),
        ),
      );
      return;
    }
    await _runDataChange(context, () => controller.setBudget(category, paise));
  }

  Future<void> setSavingsGoal(MvpController controller) async {
    final currentGoal = controller.savingsGoalPaise;
    var amount = currentGoal == null
        ? ''
        : '${currentGoal ~/ 100}.${(currentGoal % 100).toString().padLeft(2, '0')}';
    final result = await showDialog<({String amount, bool remove})>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Monthly savings goal'),
        content: TextFormField(
          key: const ValueKey('savings-goal-input'),
          initialValue: amount,
          onChanged: (value) => amount = value,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Target (INR)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          if (currentGoal != null)
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, (amount: '', remove: true)),
              child: const Text('Remove goal'),
            ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, (amount: amount, remove: false)),
            child: const Text('Save goal'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    if (result.remove) {
      await _runDataChange(context, () => controller.setSavingsGoal(null));
      return;
    }
    final paise = DemoTransaction.parseAmountPaise(result.amount);
    if (paise == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a monthly savings goal from 0.01 to 1000000.00 INR.',
          ),
        ),
      );
      return;
    }
    await _runDataChange(context, () => controller.setSavingsGoal(paise));
  }

  @override
  Widget build(BuildContext context) {
    final controller = FinAdvisorScope.of(context);
    final categories = controller.categories;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Your spending plan',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Current month: gross expenses only. Transfers and unlinked refunds are excluded.',
        ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: const Icon(Icons.savings_outlined, color: _blue),
            title: const Text('Monthly savings goal'),
            subtitle: Text(
              controller.savingsGoalPaise == null
                  ? 'Not set'
                  : '${formatPaise(controller.savingsGoalPaise!)} target',
            ),
            trailing: TextButton(
              onPressed: () => setSavingsGoal(controller),
              child: Text(
                controller.savingsGoalPaise == null ? 'Set goal' : 'Edit',
              ),
            ),
          ),
        ),
        Card(
          child: SwitchListTile(
            key: const ValueKey('budget-notification-setting'),
            title: const Text('Local budget notifications'),
            subtitle: const Text(
              'Optional and off by default. Alerts use generic wording and stay on this device.',
            ),
            value: controller.budgetNotificationsEnabled,
            onChanged: (enabled) => setBudgetNotifications(controller, enabled),
          ),
        ),
        OutlinedButton.icon(
          key: const ValueKey('manage-categories'),
          onPressed: () => manageCategories(controller),
          icon: const Icon(Icons.category_outlined),
          label: const Text('Manage categories'),
        ),
        for (final category in categories)
          Card(
            key: ValueKey('category-plan-$category'),
            color: _categoryAccent(
              category,
              controller.transactionCategories,
            ).withValues(alpha: 0.12),
            child: ListTile(
              leading: CircleAvatar(
                radius: 9,
                backgroundColor: _categoryAccent(
                  category,
                  controller.transactionCategories,
                ),
              ),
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
        for (final category in controller.overBudgetCategories())
          Card(
            child: ListTile(
              leading: const Icon(Icons.insights_outlined, color: _red),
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

class CategoryManagerDialog extends StatefulWidget {
  const CategoryManagerDialog({super.key, required this.controller});

  final MvpController controller;

  @override
  State<CategoryManagerDialog> createState() => _CategoryManagerDialogState();
}

class _CategoryManagerDialogState extends State<CategoryManagerDialog> {
  final nameController = TextEditingController();
  String? error;

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  Future<void> _addCategory() async {
    try {
      await widget.controller.addCategory(nameController.text);
      if (!mounted) return;
      nameController.clear();
      setState(() => error = null);
    } on ArgumentError {
      if (mounted) {
        setState(
          () => error = 'Use a unique category name of 1–30 characters; up to 50 categories are supported.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not save this category. Reload local data.',
        );
      }
    }
  }

  Future<void> _archiveCategory(String category) async {
    try {
      await widget.controller.archiveCategory(category);
      if (mounted) setState(() => error = null);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not remove this category.');
      }
    }
  }

  Future<void> _restoreCategory(String category) async {
    try {
      await widget.controller.restoreCategory(category);
      if (mounted) setState(() => error = null);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not restore this category.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final customCategories = widget.controller.categories.where(
      (category) => !defaultTransactionCategories.contains(category),
    );
    final standardCategories = widget.controller.categories.where(
      defaultTransactionCategories.contains,
    );
    return AlertDialog(
      title: const Text('Manage categories'),
      content: SizedBox(
        width: 400,
        height: 420,
        child: ListView(
          key: const ValueKey('category-manager-list'),
          children: [
            const Text(
              'Removing a category hides it from new entries. Existing transactions and budgets are preserved.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('new-category-name'),
              controller: nameController,
              maxLength: 30,
              decoration: InputDecoration(
                labelText: 'New category',
                errorText: error,
                suffixIcon: IconButton(
                  tooltip: 'Add category',
                  onPressed: _addCategory,
                  icon: const Icon(Icons.add),
                ),
              ),
              onSubmitted: (_) => _addCategory(),
            ),
            for (final category in customCategories)
              ListTile(
                dense: true,
                tileColor: _categoryAccent(
                  category,
                  widget.controller.transactionCategories,
                ).withValues(alpha: 0.12),
                leading: CircleAvatar(
                  radius: 7,
                  backgroundColor: _categoryAccent(
                    category,
                    widget.controller.transactionCategories,
                  ),
                ),
                title: Text(category),
                trailing: IconButton(
                  key: ValueKey('archive-category-$category'),
                  tooltip: 'Remove $category',
                  onPressed: () => _archiveCategory(category),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ),
            if (widget.controller.archivedCategories.isNotEmpty) ...[
              const Divider(),
              const Text('Removed categories'),
              for (final category in widget.controller.archivedCategories)
                ListTile(
                  dense: true,
                  tileColor: _categoryAccent(
                    category,
                    widget.controller.transactionCategories,
                  ).withValues(alpha: 0.12),
                  leading: CircleAvatar(
                    radius: 7,
                    backgroundColor: _categoryAccent(
                      category,
                      widget.controller.transactionCategories,
                    ),
                  ),
                  title: Text(category),
                  trailing: TextButton(
                    key: ValueKey('restore-category-$category'),
                    onPressed: () => _restoreCategory(category),
                    child: const Text('Restore'),
                  ),
                ),
            ],
            if (standardCategories.isNotEmpty) ...[
              const Divider(),
              const Text('Built-in categories'),
              for (final category in standardCategories)
                ListTile(
                  dense: true,
                  tileColor: _categoryAccent(
                    category,
                    widget.controller.transactionCategories,
                  ).withValues(alpha: 0.12),
                  leading: CircleAvatar(
                    radius: 7,
                    backgroundColor: _categoryAccent(
                      category,
                      widget.controller.transactionCategories,
                    ),
                  ),
                  title: Text(category),
                  subtitle: category == 'Other'
                      ? const Text('Required fallback category')
                      : null,
                  trailing: category == 'Other'
                      ? null
                      : IconButton(
                          key: ValueKey('archive-category-$category'),
                          tooltip: 'Remove $category',
                          onPressed: () => _archiveCategory(category),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

class BudgetComparisonPage extends StatelessWidget {
  const BudgetComparisonPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = FinAdvisorScope.of(context);
    final month = DateTime.now();
    final categories = controller.categoriesForMonth(month);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Category comparison',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        Text(
          'Current month: recorded expense compared with each category’s monthly budget. '
          'Transfers and refunds are excluded.',
        ),
        const SizedBox(height: 8),
        const Text('Set or edit limits in Plan.'),
        for (final category in categories)
          _CategoryBudgetComparison(
            category: category,
            categories: controller.transactionCategories,
            spent: controller.expenseForCategory(category, month: month),
            budget: controller.budgets[category],
          ),
        if (categories.isEmpty)
          const Card(
            child: ListTile(
              title: Text('No categories are available'),
              subtitle: Text('Add categories from the Plan tab.'),
            ),
          ),
      ],
    );
  }
}

class _CategoryBudgetComparison extends StatelessWidget {
  const _CategoryBudgetComparison({
    required this.category,
    required this.categories,
    required this.spent,
    required this.budget,
  });

  final String category;
  final List<String> categories;
  final int spent;
  final int? budget;

  @override
  Widget build(BuildContext context) {
    final hasBudget = budget != null && budget! > 0;
    final over = hasBudget && spent > budget!;
    final approaching = hasBudget && !over && spent * 10 >= budget! * 9;
    final statusColor = !hasBudget
        ? _blue
        : over
        ? _red
        : approaching
        ? _yellow
        : _green;
    final status = !hasBudget
        ? 'No budget set'
        : over
        ? 'Over budget by ${formatPaise(spent - budget!)}'
        : approaching
        ? 'Approaching budget'
        : 'Within budget';
    final categoryColor = _categoryAccent(category, categories);
    return Card(
      key: ValueKey('category-compare-$category'),
      color: categoryColor.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      CircleAvatar(radius: 8, backgroundColor: categoryColor),
                      const SizedBox(width: 8),
                      Expanded(child: Text(category)),
                    ],
                  ),
                ),
                Text(status, style: TextStyle(color: statusColor)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              hasBudget
                  ? '${formatPaise(spent)} spent of ${formatPaise(budget!)}'
                  : '${formatPaise(spent)} spent this month',
            ),
            if (hasBudget) ...[
              const SizedBox(height: 8),
              Semantics(
                label: '$category budget usage',
                child: LinearProgressIndicator(
                  value: (spent / budget!).clamp(0, 1).toDouble(),
                  color: statusColor,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.profileRepository,
    required this.onLockChanged,
    required this.onProfileWriteFailed,
    required this.onDisplayNameChanged,
    this.authenticate,
  });

  final LocalProfileRepository profileRepository;
  final ValueChanged<bool> onLockChanged;
  final VoidCallback onProfileWriteFailed;
  final ValueChanged<String> onDisplayNameChanged;
  final Future<bool> Function()? authenticate;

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
  String loadError = 'Local profile could not be opened.';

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
        loadError = 'Local profile could not be opened.';
      });
    }
  }

  Future<bool> _profileChange(Future<void> Function() change) async {
    setState(() => loading = true);
    try {
      await change();
      if (mounted) await _load();
      return mounted && !loadFailed;
    } catch (_) {
      if (!mounted) return false;
      widget.onProfileWriteFailed();
      setState(() {
        loading = false;
        loadFailed = true;
        loadError =
            'The change could not be confirmed and may be incomplete. '
            'Retry to reload and check your data.';
      });
      return false;
    }
  }

  Future<void> editProfile() async {
    final result = await showDialog<DemoProfile>(
      context: context,
      builder: (_) => ProfileDialog(initial: profile),
    );
    if (result == null) return;
    if (!mounted) return;
    if (await _profileChange(() => profileRepository.write(result))) {
      widget.onDisplayNameChanged(result.name);
    }
  }

  Future<void> toggleLock(bool enabled) async {
    var authenticated = false;
    try {
      authenticated =
          await (widget.authenticate?.call() ??
              auth.authenticate(
                localizedReason:
                    'Confirm device access to change TrueNorthSpend app lock',
              ));
    } catch (_) {
      authenticated = false;
    }
    if (!mounted) return;
    if (!authenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Device authentication was not completed.'),
        ),
      );
      return;
    }
    await _profileChange(() async {
      await profileRepository.setLockEnabled(enabled);
      widget.onLockChanged(enabled);
    });
  }

  Future<void> deleteAll(MvpController controller) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Permanently delete local data?'),
        content: const Text(
          'This permanently deletes all transactions, imports, budgets, and '
          'profile data stored on this device. This cannot be undone or '
          'reverted, and deleted transactions cannot be recovered.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!mounted) return;
    final onLockChanged = widget.onLockChanged;
    final deleted = await _profileChange(() async {
      await controller.deleteAllData(profileRepository);
      onLockChanged(false);
    });
    if (deleted) {
      widget.onDisplayNameChanged('');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'All local transactions and data were permanently deleted.',
            ),
          ),
        );
      }
    }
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
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(loadError, textAlign: TextAlign.center),
            ),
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
          'Use fictional details only. Profile data stays on this device. '
          'Contact details are unverified and are not used for sign-in or recovery.',
        ),
        const SizedBox(height: 16),
        Card(
          child: profile == null
              ? const ListTile(
                  leading: Icon(Icons.person_outline),
                  title: Text('No local profile'),
                  subtitle: Text('No profile saved'),
                )
              : ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(
                    profile!.name.isEmpty ? 'Local profile' : profile!.name,
                  ),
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
  late final TextEditingController nameController;
  late final TextEditingController emailController;
  late final TextEditingController phoneController;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(
      text: widget.initial?.name ?? 'Alex',
    );
    emailController = TextEditingController(
      text: widget.initial?.email ?? 'alex@example.com',
    );
    phoneController = TextEditingController(
      text: widget.initial?.phone ?? '0000000000',
    );
  }

  @override
  void dispose() {
    nameController.dispose();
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
              controller: nameController,
              maxLength: 50,
              decoration: const InputDecoration(
                labelText: 'Fictional display name',
              ),
              validator: DemoProfile.validateName,
            ),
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
                name: nameController.text.trim(),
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

class _GuideStep {
  const _GuideStep(this.title, this.message);

  final String title;
  final String message;
}

const _firstTimeGuideSteps = [
  _GuideStep(
    'Home',
    'Tap Analyze & update dashboard to review this month’s spending, budget status, and priority breakdown.',
  ),
  _GuideStep(
    'Activity',
    'Add expenses manually or choose a local statement to review. Check imported rows before saving.',
  ),
  _GuideStep(
    'Compare',
    'Compare this month’s spending in each category with its budget.',
  ),
  _GuideStep(
    'Plan',
    'Set monthly category budgets, manage categories, and optionally enable local alerts.',
  ),
  _GuideStep(
    'Profile',
    'Set a display name, manage the device lock, or permanently delete local data.',
  ),
];

class DemoHome extends StatefulWidget {
  const DemoHome({
    super.key,
    required this.profileRepository,
    required this.onLockChanged,
    required this.onProfileWriteFailed,
    required this.onDisplayNameChanged,
    required this.displayName,
    this.enableFirstTimeGuide = false,
    this.authenticate,
  });

  final LocalProfileRepository profileRepository;
  final ValueChanged<bool> onLockChanged;
  final VoidCallback onProfileWriteFailed;
  final ValueChanged<String> onDisplayNameChanged;
  final String displayName;
  final bool enableFirstTimeGuide;
  final Future<bool> Function()? authenticate;

  @override
  State<DemoHome> createState() => _DemoHomeState();
}

class _DemoHomeState extends State<DemoHome> {
  int selectedPage = 0;
  bool _guideCheckStarted = false;
  bool _guideOpen = false;

  Future<void> _showGuide({bool force = false}) async {
    if (_guideOpen || !mounted) return;
    _guideOpen = true;
    try {
      if (!force &&
          await widget.profileRepository.hasCompletedFirstTimeGuide()) {
        return;
      }
      if (!mounted) return;
      setState(() => selectedPage = 0);
      var step = 0;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, updateDialog) {
            final current = _firstTimeGuideSteps[step];
            return AlertDialog(
              key: const ValueKey('first-time-user-guide'),
              title: Text(
                'Getting started · ${step + 1} of 5 · ${current.title}',
              ),
              content: Text(current.message),
              actions: [
                TextButton(
                  key: const ValueKey('skip-user-guide'),
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Skip guide'),
                ),
                if (step > 0)
                  TextButton(
                    onPressed: () {
                      final previous = step - 1;
                      setState(() => selectedPage = previous);
                      updateDialog(() => step = previous);
                    },
                    child: const Text('Back'),
                  ),
                FilledButton(
                  key: const ValueKey('next-user-guide'),
                  onPressed: () {
                    if (step == _firstTimeGuideSteps.length - 1) {
                      Navigator.pop(dialogContext);
                      return;
                    }
                    final next = step + 1;
                    setState(() => selectedPage = next);
                    updateDialog(() => step = next);
                  },
                  child: Text(
                    step == _firstTimeGuideSteps.length - 1 ? 'Finish' : 'Next',
                  ),
                ),
              ],
            );
          },
        ),
      );
      await widget.profileRepository.markFirstTimeGuideComplete();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'The guide could not be saved. You can reopen it from the help button.',
            ),
          ),
        );
      }
    } finally {
      _guideOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = FinAdvisorScope.of(context);
    if (widget.enableFirstTimeGuide &&
        controller.loaded &&
        !_guideCheckStarted) {
      _guideCheckStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_showGuide());
      });
    }
    final pages = [
      OverviewPage(displayName: widget.displayName),
      const ActivityPage(),
      const BudgetComparisonPage(),
      const PlanPage(),
      ProfilePage(
        profileRepository: widget.profileRepository,
        onLockChanged: widget.onLockChanged,
        onProfileWriteFailed: widget.onProfileWriteFailed,
        onDisplayNameChanged: widget.onDisplayNameChanged,
        authenticate: widget.authenticate,
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.explore_rounded, color: _blue),
            SizedBox(width: 8),
            Text('TrueNorthSpend'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Open first-time user guide',
            onPressed: () => unawaited(_showGuide(force: true)),
            icon: const Icon(Icons.help_outline),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Center(child: Text('LOCAL MVP')),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: _blue,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: const Text(
              'Fictional data only. Stored locally. No network sync.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white),
            ),
          ),
          Expanded(child: pages[selectedPage]),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedPage,
        onDestinationSelected: (index) => setState(() => selectedPage = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Home',
            tooltip: 'View and analyze your spending dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Activity',
            tooltip: 'Add, import, and review transactions',
          ),
          NavigationDestination(
            icon: Icon(Icons.compare_arrows_outlined),
            label: 'Compare',
            tooltip: 'Compare spending with category budgets',
          ),
          NavigationDestination(
            icon: Icon(Icons.track_changes_outlined),
            label: 'Plan',
            tooltip: 'Set budgets and manage categories',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
            tooltip: 'Manage your name, app lock, and local data',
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

String formatSignedPaise(int paise) =>
    paise < 0 ? '− ${formatPaise(-paise)}' : formatPaise(paise);

Color _categoryAccent(String category, List<String> categories) {
  final index = categories.indexOf(category);
  final colorIndex = index >= 0 ? index : (category.hashCode & 0x7fffffff) % 50;
  final hue = (colorIndex * 137.508) % 360;
  return HSLColor.fromAHSL(1, hue, 0.56, 0.72).toColor();
}

class OverviewPage extends StatefulWidget {
  const OverviewPage({super.key, this.displayName = ''});

  final String displayName;

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage> {
  bool _analysisVisible = false;
  bool _analyzing = false;
  DateTime? _lastAnalyzedAt;

  Future<void> _analyze() async {
    setState(() {
      _analyzing = true;
      _analysisVisible = false;
    });
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    setState(() {
      _analyzing = false;
      _analysisVisible = true;
      _lastAnalyzedAt = DateTime.now();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = FinAdvisorScope.of(context);
    final theme = Theme.of(context);
    final month = DateTime.now();
    final expense = controller.totalForType('Expense', month: month);
    final need = controller.expenseForPriority('Need', month: month);
    final want = controller.expenseForPriority('Want', month: month);
    final unclassified = controller.expenseForPriority(
      'Unclassified',
      month: month,
    );
    final budget = controller.totalBudgetPaise;
    final budgetedExpenses = controller.budgetedExpenseTotal(month: month);
    final remaining = budget - budgetedExpenses;
    final overBudget = controller.overBudgetCategories(month: month);
    final budgetStatus = budget == 0
        ? 'Set category budgets'
        : budgetedExpenses > budget
        ? 'Over budget'
        : budgetedExpenses * 10 >= budget * 9
        ? 'Approaching budget'
        : 'Within budget';
    final statusColor = budget == 0
        ? _blue
        : budgetedExpenses > budget
        ? _red
        : budgetedExpenses * 10 >= budget * 9
        ? _yellow
        : _green;
    final greeting = widget.displayName.trim().isEmpty
        ? 'Good morning'
        : 'Good morning, ${widget.displayName.trim()}';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('YOUR FINANCIAL OVERVIEW', style: theme.textTheme.labelSmall),
        const SizedBox(height: 8),
        Text(greeting, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(
          'Month: ${month.year}-${month.month.toString().padLeft(2, '0')}. '
          'Gross expenses only; transfers, refunds and undated records are excluded.',
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const ValueKey('analyze-spending'),
          onPressed: _analyzing ? null : _analyze,
          icon: const Icon(Icons.analytics_outlined),
          label: const Text('Analyze & update dashboard'),
        ),
        if (_analyzing) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(
            key: ValueKey('analysis-progress'),
            color: _blue,
          ),
          const SizedBox(height: 4),
          const Text('Reviewing this month’s recorded spending…'),
        ],
        if (_analysisVisible) ...[
          const SizedBox(height: 10),
          Text('Spending observations', style: theme.textTheme.titleLarge),
          Card(
            key: const ValueKey('spending-analysis'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (expense == 0)
                    const Text('No current-month expenses are recorded yet.')
                  else ...[
                    if (overBudget.isEmpty && budget > 0)
                      const Text(
                        'No category budget has been exceeded this month.',
                      ),
                    for (final category in overBudget)
                      Text(
                        '$category: ${formatPaise(controller.expenseForCategory(category, month: month))} '
                        'spent, ${formatPaise(controller.budgets[category]!)} '
                        'budget (${formatPaise(controller.expenseForCategory(category, month: month) - controller.budgets[category]!)} over).',
                      ),
                    Text(
                      'Priority totals: Need (necessity) ${formatPaise(need)}, Want '
                      '${formatPaise(want)}, Unclassified '
                      '${formatPaise(unclassified)}.',
                    ),
                  ],
                  if (_lastAnalyzedAt != null)
                    Text(
                      'Updated ${TimeOfDay.fromDateTime(_lastAnalyzedAt!).format(context)}',
                    ),
                  const SizedBox(height: 8),
                  const Text(
                    'Based on valid, dated entries for the current month. '
                    'These are observations, not financial advice.',
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_navy, _blue],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Monthly gross expenses',
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        color: statusColor,
                      ),
                    ],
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
                  Text(
                    'Budget remaining',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  if (budget == 0)
                    const Text('Set monthly category budgets in Plan.')
                  else ...[
                    Text(
                      formatSignedPaise(remaining),
                      key: const ValueKey('home-budget-remaining'),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$budgetStatus · ${formatPaise(budgetedExpenses)} spent '
                      'against ${formatPaise(budget)} in categories with budgets',
                      style: TextStyle(color: statusColor),
                    ),
                  ],
                  const SizedBox(height: 8),
                  const Text(
                    'Remaining amount compares only categories with budgets. '
                    'Transfers and refunds are excluded.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('Budget status', style: theme.textTheme.titleLarge),
        Card(
          key: const ValueKey('wellbeing-budget-card'),
          color: _navy,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (budget == 0)
                  const Text(
                    'Set category budgets in Plan to track monthly spending against your limits.',
                  )
                else ...[
                  Row(
                    children: [
                      Icon(Icons.track_changes_outlined, color: statusColor),
                      const SizedBox(width: 8),
                      Text(
                        budgetStatus,
                        key: const ValueKey('home-budget-status'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${formatPaise(budgetedExpenses)} of ${formatPaise(budget)} '
                    'spent in categories with a monthly budget.',
                  ),
                  const SizedBox(height: 8),
                  Semantics(
                    label: 'Budget usage progress',
                    child: LinearProgressIndicator(
                      key: const ValueKey('home-budget-progress'),
                      value: (budgetedExpenses / budget).clamp(0, 1).toDouble(),
                      color: statusColor,
                      backgroundColor: _white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'The bar stops at 100%; over-budget amounts remain shown '
                    'above. Only valid, dated expense records are counted.',
                  ),
                ],
              ],
            ),
          ),
        ),
        if (overBudget.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final category in overBudget)
            Card(
              key: ValueKey('home-budget-alert-$category'),
              color: _red,
              child: ListTile(
                leading: const Icon(Icons.warning_amber_rounded, color: _white),
                title: Text('$category is over its monthly budget'),
                subtitle: Text(
                  '${formatPaise(controller.expenseForCategory(category, month: month))} '
                  'spent of ${formatPaise(controller.budgets[category]!)}.',
                ),
              ),
            ),
        ],
        const SizedBox(height: 18),
        const SizedBox(height: 18),
        Text(
          'Expense distribution by priority',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        const Text(
          'Expense amounts grouped as Need (necessity), Want, or Unclassified.',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ExpensePriorityPieChart(
              need: need,
              want: want,
              unclassified: unclassified,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('Category breakdown', style: theme.textTheme.titleLarge),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: controller.categoriesForMonth(month).map((category) {
                final amount = controller.expenseForCategory(
                  category,
                  month: month,
                );
                return amount == 0
                    ? const SizedBox.shrink()
                    : ListTile(
                        key: ValueKey('home-category-$category'),
                        tileColor: _categoryAccent(
                          category,
                          controller.transactionCategories,
                        ).withValues(alpha: 0.12),
                        leading: CircleAvatar(
                          radius: 8,
                          backgroundColor: _categoryAccent(
                            category,
                            controller.transactionCategories,
                          ),
                        ),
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
              subtitle: Text(
                'Add an expense or import a local CSV/PDF statement.',
              ),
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
                      subtitle: Text(
                        '${item.type} · ${item.category} · ${item.priority}',
                      ),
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

class _ExpenseSlice {
  const _ExpenseSlice(this.label, this.amount, this.color);

  final String label;
  final int amount;
  final Color color;
}

class ExpensePriorityPieChart extends StatelessWidget {
  const ExpensePriorityPieChart({
    super.key,
    required this.need,
    required this.want,
    required this.unclassified,
  });

  final int need;
  final int want;
  final int unclassified;

  @override
  Widget build(BuildContext context) {
    final slices = [
      _ExpenseSlice('Need (necessity)', need, _blue),
      _ExpenseSlice('Want', want, _yellow),
      _ExpenseSlice('Unclassified', unclassified, const Color(0xff9ca3af)),
    ];
    final total = slices.fold<int>(0, (sum, slice) => sum + slice.amount);
    return Column(
      children: [
        if (total == 0)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('No expense data to chart yet.'),
          )
        else
          Semantics(
            label: 'Pie chart of expense amounts by priority',
            child: SizedBox(
              width: 184,
              height: 184,
              child: CustomPaint(
                painter: _ExpensePiePainter(slices: slices, total: total),
              ),
            ),
          ),
        const SizedBox(height: 12),
        for (final slice in slices)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 7, backgroundColor: slice.color),
            title: Text(slice.label),
            trailing: Text(
              '${formatPaise(slice.amount)} · '
              '${total == 0 ? 0 : (slice.amount * 100 / total).round()}%',
            ),
          ),
      ],
    );
  }
}

class _ExpensePiePainter extends CustomPainter {
  const _ExpensePiePainter({required this.slices, required this.total});

  final List<_ExpenseSlice> slices;
  final int total;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    var startAngle = -math.pi / 2;
    for (final slice in slices) {
      if (slice.amount == 0) continue;
      final sweep = 2 * math.pi * slice.amount / total;
      canvas.drawArc(
        bounds,
        startAngle,
        sweep,
        true,
        Paint()..color = slice.color,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(_ExpensePiePainter oldDelegate) =>
      oldDelegate.total != total ||
      oldDelegate.slices.length != slices.length ||
      List.generate(slices.length, (index) {
        final old = oldDelegate.slices[index];
        final current = slices[index];
        return old.amount != current.amount || old.color != current.color;
      }).any((changed) => changed);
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
  String accountType = 'All';
  bool showAllTransactions = false;
  bool isBusy = false;
  String busyMessage = '';

  Future<void> addTransaction(MvpController controller) async {
    final result = await showDialog<DemoTransaction>(
      context: context,
      barrierDismissible: false,
      builder: (_) => TransactionDialog(categories: controller.categories),
    );
    if (result == null) return;
    if (!mounted) return;
    final saved = await _runDataChange(context, () => controller.add(result));
    if (!saved) {
      for (final attachment in result.attachments) {
        try {
          await LocalAudioInput.delete(attachment.id);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'The transaction was not saved and an attachment needs cleanup.',
                ),
              ),
            );
          }
        }
      }
    }
  }

  Future<void> editTransaction(
    MvpController controller,
    DemoTransaction transaction,
  ) async {
    final result = await showDialog<DemoTransaction>(
      context: context,
      barrierDismissible: false,
      builder: (_) => TransactionDialog(
        initial: transaction,
        categories: controller.categories,
      ),
    );
    if (result == null) return;
    if (!mounted) return;
    final saved = await _runDataChange(
      context,
      () => controller.replace(result),
    );
    if (!saved) {
      final originalIds = transaction.attachments
          .map((attachment) => attachment.id)
          .toSet();
      for (final attachment in result.attachments) {
        if (!originalIds.contains(attachment.id)) {
          try {
            await LocalAudioInput.delete(attachment.id);
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'The edit was not saved and an attachment needs cleanup.',
                  ),
                ),
              );
            }
          }
        }
      }
      return;
    }
    final retainedIds = result.attachments
        .map((attachment) => attachment.id)
        .toSet();
    for (final attachment in transaction.attachments) {
      if (!retainedIds.contains(attachment.id)) {
        try {
          await LocalAudioInput.delete(attachment.id);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Transaction saved, but an attachment could not be deleted.',
                ),
              ),
            );
          }
        }
      }
    }
  }

  Future<void> deleteTransaction(
    MvpController controller,
    DemoTransaction transaction,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete transaction?'),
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
    if (confirmed == true && mounted) {
      final removed = await _runDataChange(
        context,
        () => controller.remove(transaction.id),
      );
      if (removed) {
        for (final attachment in transaction.attachments) {
          try {
            await LocalAudioInput.delete(attachment.id);
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Transaction deleted, but an attachment could not be deleted.',
                  ),
                ),
              );
            }
          }
        }
      }
    }
  }

  Future<void> linkTransfer(
    MvpController controller,
    DemoTransaction transaction,
  ) async {
    final candidates = controller.linkableTransferCandidates(transaction);
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No matching transfer row. Both rows need the same date and '
            'amount, opposite directions, and different Cash/UPI accounts.',
          ),
        ),
      );
      return;
    }
    final selectedId = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Link transfer rows?'),
        children: candidates
            .map(
              (candidate) => SimpleDialogOption(
                onPressed: () => Navigator.pop(context, candidate.id),
                child: Text(
                  '${candidate.description}\n'
                  '${candidate.date} · ${candidate.accountType} · '
                  '${candidate.transferDirection} · ${candidate.amountText}',
                ),
              ),
            )
            .toList(),
      ),
    );
    if (selectedId != null && mounted) {
      await _runDataChange(
        context,
        () => controller.linkTransferRows(transaction.id, selectedId),
      );
    }
  }

  Future<void> unlinkTransfer(
    MvpController controller,
    DemoTransaction transaction,
  ) async {
    final groupId = transaction.transferGroupId;
    if (groupId == null) return;
    await _runDataChange(context, () => controller.unlinkTransfer(groupId));
  }

  Future<void> importTransactions(MvpController controller) async {
    CsvParseResult parsed;
    var isPdf = false;
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['csv', 'pdf'],
      );
      if (picked == null) return;
      isPdf = picked.name.toLowerCase().endsWith('.pdf');
      if (!mounted) return;
      setState(() {
        isBusy = true;
        busyMessage = isPdf ? 'Reading and processing PDF…' : 'Reading CSV…';
      });
      await Future<void>.delayed(Duration.zero);
      if (isPdf) {
        final buffer = BytesBuilder(copy: false);
        await for (final chunk in picked.readAsByteStream()) {
          if (buffer.length + chunk.length > 50 * 1024 * 1024) {
            throw const FormatException('PDF files must be 50 MB or smaller.');
          }
          buffer.add(chunk);
        }
        final text = await LocalStatementPdfOcr.recognize(buffer.takeBytes());
        parsed = PdfStatementParser.parse(text);
      } else {
        parsed = await CsvImportParser.parseStream(picked.readAsByteStream());
      }
      if (!isPdf && parsed.requiresColumnMapping) {
        if (!mounted) return;
        final mapping = await showDialog<CsvColumnMapping>(
          context: context,
          builder: (_) => CsvColumnMappingDialog(headers: parsed.headers),
        );
        if (mapping == null || !mounted) return;
        parsed = CsvImportParser.mapColumns(parsed, mapping);
      }
    } catch (error) {
      if (!mounted) return;
      final platformDetails = error is PlatformException ? error.details : null;
      final errorMessage = error is FormatException
          ? error.message
          : platformDetails is String && platformDetails.trim().isNotEmpty
          ? platformDetails
          : error is PlatformException && error.message != null
          ? error.message!
          : isPdf
          ? 'Could not read the PDF. Use an unencrypted PDF under 50 MB with '
                'complete transaction rows on 50 pages or fewer.'
          : 'Could not read the selected CSV file.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorMessage)));
      return;
    } finally {
      if (mounted && isBusy) {
        setState(() {
          isBusy = false;
          busyMessage = '';
        });
      }
    }
    if (!mounted) return;
    setState(() {
      isBusy = true;
      busyMessage = 'Preparing imported transactions…';
    });
    await Future<void>.delayed(Duration.zero);
    try {
      controller.prepareImport(parsed.rows);
    } finally {
      if (mounted) {
        setState(() {
          isBusy = false;
          busyMessage = '';
        });
      }
    }
    if (!mounted) return;
    final result = await showDialog<List<CsvImportRow>>(
      context: context,
      builder: (_) => CsvReviewDialog(
        result: CsvParseResult(
          rows: parsed.rows,
          errors: parsed.errors,
          warnings: parsed.warnings,
        ),
        title: isPdf ? 'Review PDF import' : 'Review CSV import',
        categories: controller.categories,
        onAmountChanged: (row) => row.duplicate = controller.isDuplicate(row),
      ),
    );
    if (!mounted || result == null || result.isEmpty) return;
    setState(() {
      isBusy = true;
      busyMessage = 'Saving imported transactions…';
    });
    try {
      await _runDataChange(
        context,
        () => controller.importRows(result, source: isPdf ? 'PDF' : 'CSV'),
      );
    } finally {
      if (mounted) {
        setState(() {
          isBusy = false;
          busyMessage = '';
        });
      }
    }
  }

  Future<void> undoLatestImport(MvpController controller) async {
    final importIds = controller.importIds.toList();
    if (importIds.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Undo latest import?'),
        content: const Text(
          'Imported rows from this import will be removed. Manual transactions and edits to other rows are preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Undo import'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _runDataChange(
        context,
        () => controller.undoImport(importIds.first),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = FinAdvisorScope.of(context);
    final categories = ['All', ...controller.transactionCategories];
    final filtered = controller.items.where((item) {
      final matchesSearch =
          search.isEmpty ||
          item.description.toLowerCase().contains(search.toLowerCase());
      final matchesCategory = category == 'All' || item.category == category;
      final matchesPriority = priority == 'All' || item.priority == priority;
      final matchesAccount =
          accountType == 'All' || item.accountType == accountType;
      return matchesSearch &&
          matchesCategory &&
          matchesPriority &&
          matchesAccount;
    }).toList();

    return Scaffold(
      body: Column(
        children: [
          if (isBusy) ...[
            LinearProgressIndicator(
              key: const ValueKey('activity-busy-progress'),
              color: _blue,
              backgroundColor: _navy,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  busyMessage,
                  key: const ValueKey('activity-busy-message'),
                ),
              ),
            ),
          ],
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Your transactions',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Input and import guidance'),
                  subtitle: const Text('Tap to see supported files and limits'),
                  children: const [
                    Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Search, filter, add, edit, delete, and review imports. '
                        'Choose a local file. Correct any recognized amounts '
                        'in the review screen before saving. PDF statements '
                        'create one reviewable '
                        'row per transaction and must use one transaction per line, '
                        'start each row with YYYY-MM-DD or DD/MM/YYYY, and include '
                        'a description and positive INR amount; type is optional. '
                        'PDFs are limited to 50 MB, 50 pages, and 25,000 transactions; '
                        'not every bank layout is supported. CSV files are limited '
                        'to 10 MB and 25,000 transactions. Receipts, invoices, and '
                        'bills suggest one expense from the detected total in Add '
                        'expense; review it before saving. Imports default to UPI, '
                        'Expense, and Unclassified. Transfers need a direction. '
                        'Budgets are set separately.',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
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
                    DropdownButton<String>(
                      value: priority,
                      items: const ['All', 'Need', 'Want', 'Unclassified']
                          .map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(value),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => priority = value);
                      },
                    ),
                    DropdownButton<String>(
                      key: const ValueKey('activity-account-filter'),
                      value: accountType,
                      items: const ['All', 'Cash', 'UPI', 'Unassigned']
                          .map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(value),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => accountType = value);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: isBusy
                      ? null
                      : () => importTransactions(controller),
                  icon: const Icon(Icons.upload_file_outlined),
                  label: const Text('Import CSV or PDF statement'),
                ),
                if (controller.importIds.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => undoLatestImport(controller),
                    icon: const Icon(Icons.undo),
                    label: const Text('Undo latest import'),
                  ),
                ],
                const SizedBox(height: 12),
                if (filtered.isEmpty)
                  const Card(
                    child: ListTile(title: Text('No matching transactions')),
                  )
                else
                  Card(
                    child: Column(
                      children: filtered
                          .take(showAllTransactions ? filtered.length : 5)
                          .map(
                            (item) => ListTile(
                              leading: const Icon(Icons.receipt_long_outlined),
                              title: Text(item.description),
                              subtitle: Text(
                                '${item.accountType} · ${item.category} · '
                                '${item.priority} · ${item.source}'
                                '${item.type == 'Transfer' ? ' · ${controller.transferRouteFor(item)}' : ''}',
                              ),
                              trailing: item.type == 'Transfer'
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(item.amountText),
                                        IconButton(
                                          tooltip: item.transferGroupId == null
                                              ? 'Link transfer rows'
                                              : 'Unlink transfer rows',
                                          onPressed:
                                              item.transferGroupId == null
                                              ? () => linkTransfer(
                                                  controller,
                                                  item,
                                                )
                                              : () => unlinkTransfer(
                                                  controller,
                                                  item,
                                                ),
                                          icon: Icon(
                                            item.transferGroupId == null
                                                ? Icons.link
                                                : Icons.link_off,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Text(item.amountText),
                              onTap: () => editTransaction(controller, item),
                              onLongPress: () =>
                                  deleteTransaction(controller, item),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                if (filtered.length > 5)
                  TextButton(
                    key: const ValueKey('toggle-transaction-list'),
                    onPressed: () => setState(
                      () => showAllTransactions = !showAllTransactions,
                    ),
                    child: Text(
                      showAllTransactions
                          ? 'Show first 5 transactions'
                          : 'Show all ${filtered.length} transactions',
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: isBusy ? null : () => addTransaction(controller),
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
    );
  }
}
