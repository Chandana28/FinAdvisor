import 'dart:convert';
import 'dart:typed_data';

const defaultTransactionCategories = [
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

class DemoProfile {
  const DemoProfile({this.name = '', required this.email, required this.phone});

  final String name;
  final String email;
  final String phone;

  Map<String, String> toJson() => {
    'name': name,
    'email': email,
    'phone': phone,
  };

  factory DemoProfile.fromJson(Map<String, dynamic> json) {
    return DemoProfile(
      name: json['name'] as String? ?? '',
      email: json['email'] as String,
      phone: json['phone'] as String,
    );
  }

  static String? validateName(String? value) {
    final normalized = (value ?? '').trim();
    if (normalized.isEmpty) return 'Enter a display name';
    if (normalized.length > 50 || RegExp(r'[\x00-\x1f]').hasMatch(normalized)) {
      return 'Use a name of 1–50 characters';
    }
    return null;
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

class DemoAttachment {
  const DemoAttachment({
    required this.id,
    required this.kind,
    required this.name,
  });

  final String id;
  final String kind;
  final String name;

  Map<String, String> toJson() => {'id': id, 'kind': kind, 'name': name};

  factory DemoAttachment.fromJson(Map<String, dynamic> json) => DemoAttachment(
    id: json['id'] as String,
    kind: json['kind'] as String,
    name: json['name'] as String,
  );
}

class DemoTransaction {
  const DemoTransaction({
    required this.id,
    required this.description,
    required this.amountPaise,
    required this.category,
    required this.priority,
    this.accountType = 'Unassigned',
    this.date = '',
    this.type = 'Expense',
    this.transferDirection = 'Unspecified',
    this.source = 'Manual',
    this.importId,
    this.transferGroupId,
    this.attachments = const [],
  });

  final String id;
  final String description;
  final int amountPaise;
  final String category;
  final String priority;
  final String accountType;
  final String date;
  final String type;
  final String transferDirection;
  final String source;
  final String? importId;
  final String? transferGroupId;
  final List<DemoAttachment> attachments;

  Map<String, dynamic> toJson() => {
    'id': id,
    'description': description,
    'amountPaise': amountPaise,
    'category': category,
    'priority': priority,
    'accountType': accountType,
    'date': date,
    'type': type,
    'transferDirection': transferDirection,
    'source': source,
    if (importId != null) 'importId': importId,
    if (transferGroupId != null) 'transferGroupId': transferGroupId,
    'attachments': attachments
        .map((attachment) => attachment.toJson())
        .toList(),
  };

  factory DemoTransaction.fromJson(Map<String, dynamic> json) {
    return DemoTransaction(
      id: json['id'] as String? ?? json['description'] as String,
      description: json['description'] as String,
      amountPaise: json['amountPaise'] as int,
      category: json['category'] as String? ?? 'Other',
      priority: json['priority'] as String? ?? 'Unclassified',
      accountType: json['accountType'] as String? ?? 'Unassigned',
      date: json['date'] as String? ?? '',
      type: json['type'] as String? ?? 'Expense',
      transferDirection: json['transferDirection'] as String? ?? 'Unspecified',
      source: json['source'] as String? ?? 'Manual',
      importId: json['importId'] as String?,
      transferGroupId: json['transferGroupId'] as String?,
      attachments: (json['attachments'] as List<dynamic>? ?? []).map((value) {
        if (value is! Map<String, dynamic>) {
          throw const FormatException('Invalid transaction attachment');
        }
        return DemoAttachment.fromJson(value);
      }).toList(),
    );
  }

  DemoTransaction copyWith({
    String? description,
    int? amountPaise,
    String? category,
    String? priority,
    String? accountType,
    String? date,
    String? type,
    String? transferDirection,
    String? importId,
    String? transferGroupId,
    bool clearTransferGroup = false,
    List<DemoAttachment>? attachments,
  }) {
    return DemoTransaction(
      id: id,
      description: description ?? this.description,
      amountPaise: amountPaise ?? this.amountPaise,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      accountType: accountType ?? this.accountType,
      date: date ?? this.date,
      type: type ?? this.type,
      transferDirection: transferDirection ?? this.transferDirection,
      source: source,
      importId: importId ?? this.importId,
      transferGroupId: clearTransferGroup
          ? null
          : transferGroupId ?? this.transferGroupId,
      attachments: attachments ?? this.attachments,
    );
  }

  String get amountText {
    final rupees = amountPaise ~/ 100;
    final paise = amountPaise % 100;
    final sign = switch (type) {
      'Income' || 'Refund' => '+',
      'Transfer' => '↔',
      _ => '−',
    };
    return '$sign ₹$rupees.${paise.toString().padLeft(2, '0')}';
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

  static bool isValidDate(String date) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) return false;
    final parsed = DateTime.tryParse('${date}T00:00:00');
    return parsed != null &&
        parsed.year.toString().padLeft(4, '0') == date.substring(0, 4) &&
        parsed.month.toString().padLeft(2, '0') == date.substring(5, 7) &&
        parsed.day.toString().padLeft(2, '0') == date.substring(8, 10);
  }
}

class CsvImportRow {
  CsvImportRow({
    required this.date,
    required this.description,
    required int amountPaise,
    this.category = 'Other',
    this.priority = 'Unclassified',
    this.type = 'Expense',
    this.accountType = 'UPI',
    this.transferDirection = 'Unspecified',
    this.included = true,
  }) : amountPaise = amountPaise,
       amountInput = _formatAmount(amountPaise);

  final String date;
  final String description;
  int amountPaise;
  String amountInput;
  String category;
  String priority;
  String type;
  String accountType;
  String transferDirection;
  bool included;
  bool duplicate = false;

  bool get hasCompleteReview =>
      (accountType == 'Cash' || accountType == 'UPI') &&
      (type != 'Transfer' ||
          transferDirection == 'Outgoing' ||
          transferDirection == 'Incoming');

  static String _formatAmount(int amountPaise) =>
      '${amountPaise ~/ 100}.${(amountPaise % 100).toString().padLeft(2, '0')}';
}

class CsvParseResult {
  CsvParseResult({
    required this.rows,
    required this.errors,
    this.warnings = const [],
    this.headers = const [],
    this.sourceRecords = const [],
  });

  final List<CsvImportRow> rows;
  final List<String> errors;
  final List<String> warnings;
  final List<String> headers;
  final List<CsvSourceRecord> sourceRecords;

  bool get requiresColumnMapping =>
      headers.isNotEmpty &&
      errors.length == 1 &&
      errors.single == 'Header must be exactly date,description,amount';
}

class CsvSourceRecord {
  const CsvSourceRecord({required this.line, required this.fields});

  final int line;
  final List<String> fields;
}

class CsvColumnMapping {
  const CsvColumnMapping({
    required this.date,
    required this.description,
    required this.amount,
    this.type,
  });

  final int date;
  final int description;
  final int amount;
  final int? type;
}

class CsvImportParser {
  static const maxBytes = 10 * 1024 * 1024;
  static const maxRows = 25000;

  static Future<CsvParseResult> parseStream(Stream<List<int>> stream) async {
    final buffer = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      if (buffer.length + chunk.length > maxBytes) {
        return CsvParseResult(rows: [], errors: ['File exceeds 10 MB']);
      }
      buffer.add(chunk);
    }
    return parse(buffer.takeBytes());
  }

  static CsvParseResult parse(List<int> bytes, {CsvColumnMapping? mapping}) {
    if (bytes.length > maxBytes) {
      return CsvParseResult(rows: [], errors: ['File exceeds 10 MB']);
    }

    String text;
    try {
      text = utf8.decode(bytes, allowMalformed: false);
    } on FormatException {
      return CsvParseResult(rows: [], errors: ['File is not valid UTF-8']);
    }
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    text = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final List<_CsvRecord> records;
    try {
      records = _parseRecords(text);
    } on FormatException catch (error) {
      return CsvParseResult(rows: [], errors: [error.message]);
    }
    if (records.isEmpty) {
      return CsvParseResult(rows: [], errors: ['File is empty']);
    }

    final header = records.first.fields;
    if (mapping == null &&
        (header.length != 3 ||
            header[0] != 'date' ||
            header[1] != 'description' ||
            header[2] != 'amount')) {
      return CsvParseResult(
        rows: [],
        errors: ['Header must be exactly date,description,amount'],
        headers: header,
        sourceRecords: records
            .skip(1)
            .map(
              (record) =>
                  CsvSourceRecord(line: record.line, fields: record.fields),
            )
            .toList(),
      );
    }

    final selectedColumns =
        mapping ?? const CsvColumnMapping(date: 0, description: 1, amount: 2);
    if (records.length - 1 > maxRows) {
      return CsvParseResult(
        rows: [],
        errors: ['File exceeds $maxRows transactions'],
      );
    }
    return _parseMappedRecords(header, records, selectedColumns);
  }

  static CsvParseResult mapColumns(
    CsvParseResult source,
    CsvColumnMapping mapping,
  ) {
    if (!source.requiresColumnMapping) {
      return CsvParseResult(
        rows: [],
        errors: ['Column mapping is not available for this file'],
        headers: source.headers,
      );
    }
    if (source.sourceRecords.length > maxRows) {
      return CsvParseResult(
        rows: [],
        errors: ['File exceeds $maxRows transactions'],
        headers: source.headers,
      );
    }
    final records = <_CsvRecord>[
      _CsvRecord(1, source.headers),
      ...source.sourceRecords.map(
        (record) => _CsvRecord(record.line, record.fields),
      ),
    ];
    return _parseMappedRecords(source.headers, records, mapping);
  }

  static CsvParseResult _parseMappedRecords(
    List<String> header,
    List<_CsvRecord> records,
    CsvColumnMapping mapping,
  ) {
    final columns = [
      mapping.date,
      mapping.description,
      mapping.amount,
      if (mapping.type != null) mapping.type!,
    ];
    if (columns.toSet().length != columns.length ||
        columns.any((column) => column < 0 || column >= header.length)) {
      return CsvParseResult(
        rows: [],
        errors: ['Map date, description, and amount to different columns'],
        headers: header,
      );
    }
    final rows = <CsvImportRow>[];
    final errors = <String>[];
    for (final record in records.skip(1)) {
      if (record.fields.length != header.length) {
        errors.add('Row ${record.line}: expected ${header.length} columns');
        continue;
      }
      final date = record.fields[mapping.date].trim();
      final description = record.fields[mapping.description].trim();
      final amount = record.fields[mapping.amount].trim();
      final type = mapping.type == null
          ? 'Expense'
          : _transactionType(record.fields[mapping.type!].trim());
      var valid = true;
      if (!DemoTransaction.isValidDate(date)) {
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
      if (type == null) {
        errors.add(
          'Row ${record.line}: transaction type must be Expense, Transfer, or Refund',
        );
        valid = false;
      }
      if (valid && paise != null && type != null) {
        rows.add(
          CsvImportRow(
            date: date,
            description: description,
            amountPaise: paise,
            type: type,
          ),
        );
      }
    }
    return CsvParseResult(rows: rows, errors: errors, headers: header);
  }

  static String? _transactionType(String value) {
    switch (value.toLowerCase()) {
      case 'expense':
        return 'Expense';
      case 'transfer':
        return 'Transfer';
      case 'refund':
        return 'Refund';
      default:
        return null;
    }
  }

  static List<_CsvRecord> _parseRecords(String text) {
    final records = <_CsvRecord>[];
    final fields = <String>[];
    var field = StringBuffer();
    var quoted = false;
    var closedQuote = false;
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
          closedQuote = true;
        }
      } else if (character == '"' && !quoted && field.isEmpty && !closedQuote) {
        quoted = true;
      } else if (character == ',' && !quoted) {
        fields.add(field.toString());
        field = StringBuffer();
        closedQuote = false;
      } else if (character == '\n' && !quoted) {
        fields.add(field.toString());
        records.add(_CsvRecord(recordLine, List<String>.from(fields)));
        fields.clear();
        field = StringBuffer();
        closedQuote = false;
        line++;
        recordLine = line;
      } else {
        if (!quoted && (closedQuote || character == '"')) {
          throw const FormatException('Malformed quoted CSV field');
        }
        field.write(character);
        if (character == '\n') line++;
      }
    }
    if (quoted) throw const FormatException('Unterminated quoted CSV field');
    if (field.isNotEmpty || fields.isNotEmpty || closedQuote) {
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

class PdfStatementParser {
  static const maxRows = 25000;
  static final _googlePayDate = RegExp(
    r'^(\d{1,2}\s+[A-Za-z]{3,9},?\s+\d{4})(?:\s|$)',
  );
  static final _iciciDate = RegExp(
    r'^\s*\d{1,6}\s+(\d{1,2}[./-]\d{1,2}[./-]\d{4})(?=\s|$)',
  );
  static final _currencyAmount = RegExp(
    r'(?:₹|INR\s*|Rs\.?\s*)([\d][\d,]*(?:\.\d{1,2})?)',
    caseSensitive: false,
  );
  static final _numericAmount = RegExp(r'\d[\d,]*(?:\.\d{1,2})?');

  static CsvParseResult parse(String text) {
    final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lower = normalized.toLowerCase();
    if (lower.contains('transaction statement') &&
        lower.contains('upi reference number')) {
      return _parseGooglePay(normalized);
    }
    if (lower.contains('statement of transactions') &&
        lower.contains('withdrawal') &&
        lower.contains('deposit')) {
      return _parseIciciTable(normalized);
    }
    return _parseDatedRows(normalized);
  }

  static CsvParseResult _parseDatedRows(String normalized) {
    final rows = <CsvImportRow>[];
    final errors = <String>[];
    var candidateRows = 0;
    final lines = normalized.split('\n');

    for (var index = 0; index < lines.length; index++) {
      final line = lines[index].trim();
      final dateMatch = RegExp(
        r'^(\d{1,4}[-/.]\d{1,2}[-/.]\d{2,4})(?=$|[\s,|\t])',
      ).firstMatch(line);
      if (dateMatch == null) continue;

      candidateRows++;
      if (candidateRows > maxRows) {
        errors.add('PDF exceeds $maxRows transactions');
        break;
      }

      final rowNumber = index + 1;
      final date = _normalizeStatementDate(dateMatch.group(1)!);
      final fields = _parseFields(line.substring(dateMatch.end).trim());
      var valid = true;

      if (date == null) {
        errors.add(
          'PDF row $rowNumber: invalid date; use YYYY-MM-DD or DD/MM/YYYY',
        );
        valid = false;
      }
      if (fields == null) {
        errors.add(
          'PDF row $rowNumber: expected a description and positive INR amount',
        );
        continue;
      }

      final description = fields.description.trim();
      if (description.isEmpty || description.length > 100) {
        errors.add('PDF row $rowNumber: invalid description');
        valid = false;
      }

      final normalizedAmount = fields.amount
          .replaceFirst(
            RegExp(r'^(?:₹|INR|Rs\.?)\s*', caseSensitive: false),
            '',
          )
          .replaceAll(',', '')
          .trim();
      final amountPaise = DemoTransaction.parseAmountPaise(normalizedAmount);
      if (amountPaise == null) {
        errors.add('PDF row $rowNumber: amount must be positive INR');
        valid = false;
      }

      final type = fields.type == null
          ? 'Expense'
          : CsvImportParser._transactionType(fields.type!.trim());
      if (type == null) {
        errors.add(
          'PDF row $rowNumber: type must be Expense, Transfer, or Refund',
        );
        valid = false;
      }

      if (valid && amountPaise != null && type != null) {
        rows.add(
          CsvImportRow(
            date: date!,
            description: description,
            amountPaise: amountPaise,
            type: type,
          ),
        );
      }
    }

    if (candidateRows == 0) {
      errors.add(
        'PDF has no transaction rows. Each row must start with an ISO date, '
        'description, and positive INR amount.',
      );
    }
    if (errors.isNotEmpty) {
      return CsvParseResult(rows: [], errors: errors);
    }
    return CsvParseResult(rows: rows, errors: const []);
  }

  static CsvParseResult _parseGooglePay(String text) {
    final blocks = <List<String>>[];
    List<String>? current;
    for (final rawLine in text.split('\n')) {
      final line = rawLine.trim();
      if (_googlePayDate.hasMatch(line)) {
        current = [line];
        blocks.add(current);
      } else if (current != null) {
        current.add(line);
      }
    }

    final rows = <CsvImportRow>[];
    final errors = <String>[];
    final warnings = <String>[];
    var skippedCredits = 0;
    var skippedRows = 0;
    for (final block in blocks) {
      if (rows.length + skippedCredits + skippedRows >= maxRows) {
        errors.add('PDF exceeds $maxRows transactions');
        break;
      }
      final content = block.join('\n');
      if (RegExp(
        r'\bReceived\s+from\b',
        caseSensitive: false,
      ).hasMatch(content)) {
        skippedCredits++;
        continue;
      }

      final isTopUp = RegExp(
        r'\btop[\s-]?up\s+to\s+UPI\s+Lite\b',
        caseSensitive: false,
      ).hasMatch(content);
      String? actionLine;
      for (final line in block) {
        if (RegExp(
          isTopUp ? r'\btop[\s-]?up\s+to\s+UPI\s+Lite\b' : r'\bPaid\s+to\b',
          caseSensitive: false,
        ).hasMatch(line)) {
          actionLine = line;
          break;
        }
      }
      if (actionLine == null) {
        skippedRows++;
        continue;
      }

      final date = _normalizeMonthNameDate(block.first);
      if (date == null) {
        errors.add('PDF row: invalid Google Pay transaction date');
        continue;
      }
      final amountText =
          _currencyAmount.firstMatch(content)?.group(1) ??
          RegExp(r'([\d][\d,]*(?:\.\d{1,2})?)\s*$')
              .firstMatch(actionLine)
              ?.group(1);
      final amountPaise = amountText == null
          ? null
          : DemoTransaction.parseAmountPaise(amountText.replaceAll(',', ''));
      if (amountPaise == null) {
        errors.add('PDF row $date: could not read a positive INR amount');
        continue;
      }

      final description = isTopUp
          ? 'UPI Lite top-up'
          : _googlePayDescription(actionLine);
      if (description.isEmpty || description.length > 100) {
        errors.add('PDF row $date: invalid transaction description');
        continue;
      }
      rows.add(
        CsvImportRow(
          date: date,
          description: description,
          amountPaise: amountPaise,
          type: isTopUp ? 'Transfer' : 'Expense',
          transferDirection: isTopUp ? 'Outgoing' : 'Unspecified',
        ),
      );
    }

    if (skippedCredits > 0) {
      warnings.add(
        '$skippedCredits incoming credits were skipped; this import supports '
        'expenses and transfers, not income.',
      );
    }
    if (skippedRows > 0) {
      warnings.add(
        '$skippedRows statement rows were not recognized as outgoing '
        'payments or UPI Lite top-ups.',
      );
    }
    if (errors.isNotEmpty) {
      return CsvParseResult(rows: [], errors: errors, warnings: warnings);
    }
    if (rows.isEmpty) {
      errors.add('PDF has no supported outgoing transaction rows.');
    }
    return CsvParseResult(rows: rows, errors: errors, warnings: warnings);
  }

  static String _googlePayDescription(String line) {
    final paidTo = RegExp(
      r'\bPaid\s+to\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(line);
    if (paidTo == null) return '';
    var description = paidTo.group(1)!.trim();
    final currency = _currencyAmount.firstMatch(description);
    if (currency != null) {
      description = description.substring(0, currency.start).trim();
    } else {
      description = description
          .replaceFirst(RegExp(r'\s+[\d][\d,]*(?:\.\d{1,2})?\s*$'), '')
          .trim();
    }
    return description.replaceAll(RegExp(r'\s+'), ' ');
  }

  static CsvParseResult _parseIciciTable(String text) {
    final lines = text.split('\n');
    final rowStart = <int>[];
    final dateMatches = <RegExpMatch>[];
    int? withdrawalColumn;
    int? depositColumn;
    int? balanceColumn;
    for (var index = 0; index < lines.length; index++) {
      final lower = lines[index].toLowerCase();
      final withdrawal = lower.indexOf('withdrawal');
      final deposit = lower.indexOf('deposit');
      final balance = lower.indexOf('balance');
      if (withdrawal >= 0) withdrawalColumn = withdrawal;
      if (deposit >= 0) depositColumn = deposit;
      if (balance >= 0) balanceColumn = balance;
      final match = _iciciDate.firstMatch(lines[index]);
      if (match != null) {
        rowStart.add(index);
        dateMatches.add(match);
      }
    }

    final rows = <CsvImportRow>[];
    final errors = <String>[];
    final warnings = <String>[];
    var skippedCredits = 0;
    var skippedAmbiguousRows = 0;
    for (var rowIndex = 0; rowIndex < rowStart.length; rowIndex++) {
      if (rowIndex >= maxRows) {
        errors.add('PDF exceeds $maxRows transactions');
        break;
      }
      final lineIndex = rowStart[rowIndex];
      final line = lines[lineIndex];
      final match = dateMatches[rowIndex];
      final tailOffset = match.end;
      final amounts = _numericAmount.allMatches(line.substring(tailOffset));
      final amountMatches = amounts.toList();
      final nextRow = rowIndex + 1 < rowStart.length
          ? rowStart[rowIndex + 1]
          : lines.length;
      final description = _iciciDescription(lines, lineIndex + 1, nextRow);
      if (amountMatches.isEmpty || description.isEmpty) {
        skippedAmbiguousRows++;
        continue;
      }

      if (withdrawalColumn == null || depositColumn == null) {
        skippedAmbiguousRows++;
        continue;
      }
      final withdrawalCenter = balanceColumn == null
          ? withdrawalColumn + 'withdrawal'.length ~/ 2
          : (withdrawalColumn + depositColumn) ~/ 2;
      final depositCenter = balanceColumn == null
          ? depositColumn + 'deposit'.length ~/ 2
          : (depositColumn + balanceColumn) ~/ 2;
      var amountMatch = amountMatches.first;
      var closestColumnDistance = _iciciColumnDistance(
        tailOffset + amountMatch.start + amountMatch.group(0)!.length ~/ 2,
        withdrawalCenter,
        depositCenter,
      );
      for (final candidate in amountMatches.skip(1)) {
        final distance = _iciciColumnDistance(
          tailOffset + candidate.start + candidate.group(0)!.length ~/ 2,
          withdrawalCenter,
          depositCenter,
        );
        if (distance < closestColumnDistance) {
          amountMatch = candidate;
          closestColumnDistance = distance;
        }
      }
      final amountCenter =
          tailOffset + amountMatch.start + amountMatch.group(0)!.length ~/ 2;
      final withdrawalDistance = (amountCenter - withdrawalCenter).abs();
      final depositDistance = (amountCenter - depositCenter).abs();
      if ((withdrawalDistance - depositDistance).abs() < 2) {
        skippedAmbiguousRows++;
        continue;
      }
      if (depositDistance < withdrawalDistance) {
        skippedCredits++;
        continue;
      }

      final date = _normalizeStatementDate(match.group(1)!);
      final amountPaise = DemoTransaction.parseAmountPaise(
        amountMatch.group(0)!.replaceAll(',', ''),
      );
      if (date == null || amountPaise == null) {
        errors.add('PDF row ${lineIndex + 1}: invalid date or amount');
        continue;
      }
      final block = lines.sublist(lineIndex + 1, nextRow).join('\n');
      final isRecurringDeposit = RegExp(
        r'\bto\s+RD\s+ac\b',
        caseSensitive: false,
      ).hasMatch(block);
      final isTransfer = RegExp(
        r'\bUPI\s+LITE\b|\bUPL/|\bto\s+RD\s+ac\b|self\s+transfer|internal\s+fund\s+transfer',
        caseSensitive: false,
      ).hasMatch(block);
      rows.add(
        CsvImportRow(
          date: date,
          description: isRecurringDeposit
              ? 'Recurring deposit transfer'
              : description,
          amountPaise: amountPaise,
          type: isTransfer ? 'Transfer' : 'Expense',
          transferDirection: isTransfer ? 'Outgoing' : 'Unspecified',
        ),
      );
    }

    if (skippedCredits > 0) {
      warnings.add(
        '$skippedCredits deposits/credits were skipped; this import supports '
        'expenses and transfers, not income.',
      );
    }
    if (skippedAmbiguousRows > 0) {
      warnings.add(
        '$skippedAmbiguousRows rows could not be identified confidently and '
        'were skipped.',
      );
    }
    if (errors.isNotEmpty) {
      return CsvParseResult(rows: [], errors: errors, warnings: warnings);
    }
    if (rows.isEmpty) {
      errors.add(
        'PDF has no readable withdrawals. Check that the OCR preserved the '
        'withdrawal and deposit columns.',
      );
    }
    return CsvParseResult(rows: rows, errors: errors, warnings: warnings);
  }

  static int _iciciColumnDistance(int position, int withdrawal, int deposit) {
    final withdrawalDistance = (position - withdrawal).abs();
    final depositDistance = (position - deposit).abs();
    return withdrawalDistance < depositDistance
        ? withdrawalDistance
        : depositDistance;
  }

  static String _iciciDescription(List<String> lines, int start, int end) {
    final ignored = RegExp(
      r'^(?:UPI/|UPL/|ACH/|NACH/|BANK/|AMOUNT\s*\(INR\)|'
      r'CHEQUE NUMBER|TRANSACTION REMARKS|WWW\.|NEVER SHARE|'
      r'PLEASE CALL|SINCERELY|TEAM ICICI)',
      caseSensitive: false,
    );
    for (final rawLine in lines.sublist(start, end)) {
      final description = rawLine.trim();
      if (description.isEmpty || ignored.hasMatch(description)) continue;
      if (description.length <= 100) return description;
    }
    return '';
  }

  static String? _normalizeMonthNameDate(String line) {
    final match = _googlePayDate.firstMatch(line.trim());
    if (match == null) return null;
    final date = RegExp(r'^(\d{1,2})\s+([A-Za-z]+),?\s+(\d{4})$')
        .firstMatch(match.group(1)!);
    if (date == null) return null;
    const months = {
      'jan': 1,
      'january': 1,
      'feb': 2,
      'february': 2,
      'mar': 3,
      'march': 3,
      'apr': 4,
      'april': 4,
      'may': 5,
      'jun': 6,
      'june': 6,
      'jul': 7,
      'july': 7,
      'aug': 8,
      'august': 8,
      'sep': 9,
      'september': 9,
      'oct': 10,
      'october': 10,
      'nov': 11,
      'november': 11,
      'dec': 12,
      'december': 12,
    };
    final day = int.parse(date.group(1)!);
    final month = months[date.group(2)!.toLowerCase()];
    final year = int.parse(date.group(3)!);
    if (month == null) return null;
    final parsed = DateTime(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      return null;
    }
    return '${year.toString().padLeft(4, '0')}-'
        '${month.toString().padLeft(2, '0')}-'
        '${day.toString().padLeft(2, '0')}';
  }

  static String? _normalizeStatementDate(String value) {
    final parts = value.split(RegExp(r'[-/.]'));
    if (parts.length != 3) return null;
    final numbers = parts.map(int.tryParse).toList();
    if (numbers.any((part) => part == null)) return null;
    final yearFirst = parts[0].length == 4;
    final year = numbers[yearFirst ? 0 : 2]!;
    final month = numbers[1]!;
    final day = numbers[yearFirst ? 2 : 0]!;
    final normalized =
        '${year.toString().padLeft(4, '0')}-'
        '${month.toString().padLeft(2, '0')}-'
        '${day.toString().padLeft(2, '0')}';
    return DemoTransaction.isValidDate(normalized) ? normalized : null;
  }

  static _PdfStatementFields? _parseFields(String value) {
    final separator = value.contains('|')
        ? '|'
        : value.contains('\t')
        ? '\t'
        : null;
    if (separator == null) {
      final spaceSeparated = _parseSpaceSeparatedFields(value);
      if (spaceSeparated != null) return spaceSeparated;
      if (!value.contains(',')) return null;
    }

    final parts = value
        .split(separator ?? ',')
        .map((part) => part.trim())
        .toList();
    if (parts.isNotEmpty && parts.first.isEmpty) parts.removeAt(0);
    while (parts.isNotEmpty && parts.last.isEmpty) {
      parts.removeLast();
    }
    if (parts.length < 2) return null;

    String? type;
    if (parts.length >= 3 && _isTypeToken(parts.last)) {
      type = parts.removeLast();
    }
    if (parts.length < 2) return null;
    final amount = parts.removeLast();
    final description = parts.join(separator ?? ',').trim();
    return _PdfStatementFields(
      description: description,
      amount: amount,
      type: type,
    );
  }

  static _PdfStatementFields? _parseSpaceSeparatedFields(String value) {
    var remaining = value.trim();
    String? type;
    final typeMatch = RegExp(r'^(.*\S)\s+([A-Za-z]+)$').firstMatch(remaining);
    if (typeMatch != null) {
      remaining = typeMatch.group(1)!;
      type = typeMatch.group(2);
    }

    final amountMatch = RegExp(
      r'^(.*?)\s+((?:₹\s*|INR\s*|Rs\.?\s*)?[\d][\d,]*(?:\.\d{1,2})?)$',
      caseSensitive: false,
    ).firstMatch(remaining);
    if (amountMatch == null) return null;
    return _PdfStatementFields(
      description: amountMatch
          .group(1)!
          .trim()
          .replaceFirst(RegExp(r'[,;]\s*$'), ''),
      amount: amountMatch.group(2)!.trim(),
      type: type,
    );
  }

  static bool _isTypeToken(String value) =>
      RegExp(r'^[A-Za-z]+$').hasMatch(value);
}

class _PdfStatementFields {
  const _PdfStatementFields({
    required this.description,
    required this.amount,
    this.type,
  });

  final String description;
  final String amount;
  final String? type;
}
