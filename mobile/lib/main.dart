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
    this.controller,
    this.profileRepository,
    this.authenticate,
  });

  final bool checkAppLock;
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
    setState(() {
      if (controller.writeFailed) {
        _storageError = true;
        _checking = false;
      }
    });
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

  Future<void> _start() async {
    setState(() {
      _checking = true;
      _storageError = false;
      _profileWriteFailed = false;
    });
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
      await profileRepository.read();
      final enabled = await profileRepository.isLockEnabled();
      if (!mounted) return;
      setState(() {
        _deletionPending = false;
        _lockEnabled = enabled;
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
  });

  final CsvParseResult result;
  final String title;

  @override
  State<CsvReviewDialog> createState() => _CsvReviewDialogState();
}

class _CsvReviewDialogState extends State<CsvReviewDialog> {
  String? validationError;

  void _confirmImport(List<CsvImportRow> rows) {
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
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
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
                    'Rows default to UPI, Expense, and Unclassified. Change '
                    'these values as needed. Transfer rows need an '
                    'incoming/outgoing direction; matching rows can be linked '
                    'after import.',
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
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              children: [
                                DropdownButton<String>(
                                  key: ValueKey('import-type-$index'),
                                  isDense: true,
                                  isExpanded: true,
                                  value: row.type,
                                  items: const ['Expense', 'Transfer', 'Refund']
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
                                          row.transferDirection = 'Unspecified';
                                        } else if (row.transferDirection !=
                                                'Outgoing' &&
                                            row.transferDirection !=
                                                'Incoming') {
                                          row.transferDirection = 'Unspecified';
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
                                  isExpanded: true,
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
  const ProfilePage({
    super.key,
    required this.profileRepository,
    required this.onLockChanged,
    required this.onProfileWriteFailed,
    this.authenticate,
  });

  final LocalProfileRepository profileRepository;
  final ValueChanged<bool> onLockChanged;
  final VoidCallback onProfileWriteFailed;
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

  Future<void> _profileChange(Future<void> Function() change) async {
    setState(() => loading = true);
    try {
      await change();
      if (mounted) await _load();
    } catch (_) {
      if (!mounted) return;
      widget.onProfileWriteFailed();
      setState(() {
        loading = false;
        loadFailed = true;
        loadError =
            'The change could not be confirmed and may be incomplete. '
            'Retry to reload and check your data.';
      });
    }
  }

  Future<void> editProfile() async {
    final result = await showDialog<DemoProfile>(
      context: context,
      builder: (_) => ProfileDialog(initial: profile),
    );
    if (result == null) return;
    if (!mounted) return;
    await _profileChange(() => profileRepository.write(result));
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
      authenticated =
          await (widget.authenticate?.call() ??
              auth.authenticate(
                localizedReason:
                    'Confirm deletion of all local TrueNorthSpend data',
              ));
    } catch (_) {
      authenticated = false;
    }
    if (!authenticated) return;

    if (!mounted) return;
    final onLockChanged = widget.onLockChanged;
    await _profileChange(() async {
      await controller.deleteAllData(profileRepository);
      onLockChanged(false);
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
          'One fictional local profile. Contact details are unverified and '
          'are not used for sign-in or recovery.',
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
  const DemoHome({
    super.key,
    required this.profileRepository,
    required this.onLockChanged,
    required this.onProfileWriteFailed,
    this.authenticate,
  });

  final LocalProfileRepository profileRepository;
  final ValueChanged<bool> onLockChanged;
  final VoidCallback onProfileWriteFailed;
  final Future<bool> Function()? authenticate;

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
      ProfilePage(
        profileRepository: widget.profileRepository,
        onLockChanged: widget.onLockChanged,
        onProfileWriteFailed: widget.onProfileWriteFailed,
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

String formatSignedPaise(int paise) =>
    paise < 0 ? '− ${formatPaise(-paise)}' : formatPaise(paise);

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = FinAdvisorScope.of(context);
    final theme = Theme.of(context);
    final month = DateTime.now();
    final expense = controller.totalForType('Expense', month: month);
    final need = controller.expenseForPriority('Need', month: month);
    final want = controller.expenseForPriority('Want', month: month);
    final income = controller.totalForType('Income', month: month);
    final net = income - expense;
    final savingsGoal = controller.savingsGoalPaise;
    final savingsProgress = controller.savingsProgressPercent(month: month);
    final savingsTitle = controller.savingsMilestoneTitle(month: month);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('YOUR FINANCIAL OVERVIEW', style: theme.textTheme.labelSmall),
        const SizedBox(height: 8),
        Text('Good morning, Alex', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(
          'Month: ${month.year}-${month.month.toString().padLeft(2, '0')}. '
          'Gross expenses only; transfers, refunds and undated records are excluded.',
        ),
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
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Monthly gross expenses',
                        style: TextStyle(color: Colors.white70),
                      ),
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        color: _white,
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
                    'Income minus expenses',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.account_balance_wallet_outlined,
                      ),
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
        ),
        const SizedBox(height: 18),
        Text('Your financial wellbeing', style: theme.textTheme.titleLarge),
        Card(
          key: const ValueKey('wellbeing-goal-card'),
          color: _navy,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (savingsGoal == null)
                  const Text(
                    'Set a monthly savings goal in Plan to see progress from the income and expenses recorded here.',
                  )
                else if (income == 0)
                  Text(
                    'Your monthly target is ${formatPaise(savingsGoal)}. '
                    'Add recorded income for this month to estimate progress.',
                  )
                else ...[
                  Row(
                    children: [
                      Icon(
                        savingsTitle == 'Goal Achiever'
                            ? Icons.emoji_events_outlined
                            : Icons.savings_outlined,
                        color: _navy,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        savingsTitle ?? 'Monthly goal progress',
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${formatPaise(net > 0 ? net : 0)} of '
                    '${formatPaise(savingsGoal)} recorded net toward this month’s goal',
                  ),
                  const SizedBox(height: 8),
                  Semantics(
                    label: '$savingsProgress% of monthly savings goal',
                    child: LinearProgressIndicator(
                      value: savingsProgress! / 100,
                      color: _blue,
                      backgroundColor: _white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Recorded net this month: ${formatSignedPaise(net)}. '
                    'Estimate from entries in this app, not an account balance. '
                    'Milestone title updates when records change.',
                  ),
                ],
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
                    final amount = controller.expenseForCategory(
                      category,
                      month: month,
                    );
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

  Future<void> addTransaction(MvpController controller) async {
    final result = await showDialog<DemoTransaction>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const TransactionDialog(),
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
      builder: (_) => TransactionDialog(initial: transaction),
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
    }
    controller.prepareImport(parsed.rows);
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
      ),
    );
    if (!mounted || result == null || result.isEmpty) return;
    await _runDataChange(
      context,
      () => controller.importRows(result, source: isPdf ? 'PDF' : 'CSV'),
    );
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
      final matchesAccount =
          accountType == 'All' || item.accountType == accountType;
      return matchesSearch &&
          matchesCategory &&
          matchesPriority &&
          matchesAccount;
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
          const Text('Search, filter, add, edit, delete, and review imports.'),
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
              DropdownButton<String>(
                key: const ValueKey('activity-account-filter'),
                value: accountType,
                items: const ['All', 'Cash', 'UPI', 'Unassigned']
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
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
            onPressed: () => importTransactions(controller),
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Import CSV or PDF statement'),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Choose a local file. PDF statements create one reviewable row '
              'per transaction and must use one transaction per line, start '
              'each row with YYYY-MM-DD or DD/MM/YYYY, and include a '
              'description and positive INR amount; type is optional. '
              'PDFs are limited to 50 MB, 50 pages, and 25,000 transactions; '
              'not every bank layout is supported. CSV files are limited to '
              '10 MB and 25,000 transactions. '
              'Receipts, invoices, and bills suggest one expense from the '
              'detected total in Add expense; review it before saving. '
              'Saved entries can be edited later. '
              'Choose Cash or UPI for each imported row; set transfer '
              'direction and link matching rows after import. Invalid PDF '
              'rows reject the whole file. Budgets are set separately.',
            ),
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
                                    onPressed: item.transferGroupId == null
                                        ? () => linkTransfer(controller, item)
                                        : () =>
                                              unlinkTransfer(controller, item),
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
