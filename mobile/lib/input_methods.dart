import 'package:flutter/services.dart';

class LocalAudioInput {
  static const _channel = MethodChannel('truenorthspend/input');

  static Future<String> transcribe() async {
    final result = await _channel.invokeMethod<String>('transcribe');
    if (result == null || result.trim().isEmpty) {
      throw const FormatException('No speech was recognized.');
    }
    return result.trim();
  }

  static Future<void> cancelTranscription() =>
      _channel.invokeMethod<void>('cancelTranscription');

  static Future<void> startRecording() =>
      _channel.invokeMethod<void>('startRecording');

  static Future<String> stopRecording() async {
    final id = await _channel.invokeMethod<String>('stopRecording');
    if (id == null || id.isEmpty) {
      throw const FormatException('The voice note was not saved.');
    }
    return id;
  }

  static Future<String> storeAttachment(Uint8List bytes, String kind) async {
    final id = await _channel.invokeMethod<String>('storeAttachment', {
      'bytes': bytes,
      'kind': kind,
    });
    if (id == null || id.isEmpty) {
      throw const FormatException('The local attachment was not saved.');
    }
    return id;
  }

  static Future<void> play(String id) =>
      _channel.invokeMethod<void>('play', {'id': id});

  static Future<void> stopPlayback() =>
      _channel.invokeMethod<void>('stopPlayback');

  static Future<void> delete(String id) =>
      _channel.invokeMethod<void>('delete', {'id': id});

  static Future<void> deleteAll() => _channel.invokeMethod<void>('deleteAll');
}

class LocalReceiptOcr {
  static const _channel = MethodChannel('truenorthspend/input');

  static Future<String> recognize(Uint8List bytes) async {
    final text = await _channel.invokeMethod<String>('recognizeReceipt', {
      'bytes': bytes,
    });
    if (text == null || text.trim().isEmpty) {
      throw const FormatException('No readable text was found in the receipt.');
    }
    return text.trim();
  }
}

class LocalStatementPdfOcr {
  static const _channel = MethodChannel('truenorthspend/input');

  static Future<String> recognize(Uint8List bytes) async {
    final text = await _channel.invokeMethod<String>('recognizeStatementPdf', {
      'bytes': bytes,
    });
    if (text == null || text.trim().isEmpty) {
      throw const FormatException(
        'No readable transaction data was found in the PDF.',
      );
    }
    return text.trim();
  }
}

class VoiceTransactionDraft {
  const VoiceTransactionDraft({
    required this.transcript,
    required this.description,
    this.amount,
    this.date,
  });

  final String transcript;
  final String description;
  final String? amount;
  final String? date;

  static VoiceTransactionDraft parse(
    String transcript, {
    DateTime? referenceDate,
  }) {
    final today = referenceDate ?? DateTime.now();
    final spokenText = transcript.replaceAllMapped(
      RegExp(r'([a-z])([A-Z])'),
      (match) => '${match.group(1)} ${match.group(2)}',
    );
    final dateField = _voiceDate(spokenText, today);
    final withoutDate = _blankMatch(spokenText, dateField?.match);
    final amountField = _voiceAmount(withoutDate);
    var description = _blankMatch(withoutDate, amountField?.match)
        .replaceAll(
          RegExp(
            r'\b(?:i|spent|paid|bought|purchased|purchase|expense|rupees?|inr|rs\.?)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(
          RegExp(
            r'^\s*(?:at|for|on)\s+|\s+(?:at|for|on)\s*$',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[\s,.;:]+|[\s,.;:]+$'), '')
        .trim();
    if (description.isEmpty) description = spokenText.trim();
    return VoiceTransactionDraft(
      transcript: transcript,
      description: description,
      amount: amountField?.value,
      date: dateField?.value,
    );
  }
}

class _VoiceField {
  const _VoiceField(this.match, this.value);

  final Match match;
  final String value;
}

String _blankMatch(String value, Match? match) {
  if (match == null) return value;
  return value.replaceRange(match.start, match.end, ' ');
}

_VoiceField? _voiceDate(String transcript, DateTime today) {
  final patterns = [
    RegExp(r'\b\d{4}[-/.]\d{1,2}[-/.]\d{1,2}\b'),
    RegExp(r'\b\d{1,2}[-/.]\d{1,2}[-/.]\d{4}\b'),
    RegExp(r'\b(?:today|yesterday|tomorrow)\b', caseSensitive: false),
    RegExp(
      r'\b(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|'
      r'jul(?:y)?|aug(?:ust)?|sep(?:tember)?|oct(?:ober)?|nov(?:ember)?|'
      r'dec(?:ember)?)\.?\s+\d{1,2}(?:st|nd|rd|th)?(?:,?\s+\d{4})?\b',
      caseSensitive: false,
    ),
    RegExp(
      r'\b\d{1,2}(?:st|nd|rd|th)?\s+(?:of\s+)?(?:jan(?:uary)?|feb(?:ruary)?|'
      r'mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|'
      r'sep(?:tember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)'
      r'\.?(?:,?\s+\d{4})?\b',
      caseSensitive: false,
    ),
  ];
  for (final pattern in patterns) {
    for (final match in pattern.allMatches(transcript)) {
      final date = _normalizeVoiceDate(match[0]!, today);
      if (date != null) return _VoiceField(match, date);
    }
  }
  return null;
}

String? _normalizeVoiceDate(String value, DateTime today) {
  final normalized = value.toLowerCase().trim();
  final relative = switch (normalized) {
    'today' => today,
    'yesterday' => today.subtract(const Duration(days: 1)),
    'tomorrow' => today.add(const Duration(days: 1)),
    _ => null,
  };
  if (relative != null) return _formatVoiceDate(relative);

  final numericParts = normalized.split(RegExp(r'[-/.]'));
  if (numericParts.length == 3 &&
      numericParts.every((part) => int.tryParse(part) != null)) {
    final first = numericParts[0];
    final yearFirst = first.length == 4;
    final year = int.parse(yearFirst ? first : numericParts[2]);
    final month = int.parse(numericParts[yearFirst ? 1 : 1]);
    final day = int.parse(numericParts[yearFirst ? 2 : 0]);
    return _formatValidatedVoiceDate(year, month, day);
  }

  final monthNames = <String, int>{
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
  final parts = normalized
      .replaceAll(',', '')
      .replaceAll('.', '')
      .replaceAllMapped(
        RegExp(r'(\d)(?:st|nd|rd|th)\b'),
        (match) => match.group(1)!,
      )
      .split(RegExp(r'\s+'));
  final monthIndex = parts.indexWhere((part) => monthNames.containsKey(part));
  if (monthIndex < 0) return null;
  final dayToken = monthIndex == 0
      ? parts.elementAtOrNull(1)
      : monthIndex > 1 && parts[monthIndex - 1] == 'of'
      ? parts[monthIndex - 2]
      : parts[monthIndex - 1];
  if (dayToken == null) return null;
  final day = int.tryParse(dayToken);
  final yearToken = parts.skip(monthIndex + 1).firstOrNull;
  final year = yearToken == null ? today.year : int.tryParse(yearToken);
  if (day == null || year == null) return null;
  return _formatValidatedVoiceDate(year, monthNames[parts[monthIndex]]!, day);
}

String? _formatValidatedVoiceDate(int year, int month, int day) {
  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return _formatVoiceDate(date);
}

String _formatVoiceDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

_VoiceField? _voiceAmount(String transcript) {
  final numericPatterns = [
    RegExp(
      r'(?:₹|INR\s*|Rs\.?\s*)(\d[\d,]*(?:\.\d{1,2})?)',
      caseSensitive: false,
    ),
    RegExp(
      r'\b(\d[\d,]*(?:\.\d{1,2})?)\s*(?:rupees?|INR\b|Rs\.?)',
      caseSensitive: false,
    ),
    RegExp(r'\b\d[\d,]*\.\d{1,2}\b'),
  ];
  for (final pattern in numericPatterns) {
    final match = pattern.firstMatch(transcript);
    if (match != null) {
      final capturedValue = match.groupCount == 0
          ? match.group(0)!
          : match.group(1) ?? match.group(0)!;
      final value = capturedValue
          .replaceAll(
            RegExp(r'^(?:₹|INR\s*|Rs\.?\s*)', caseSensitive: false),
            '',
          )
          .replaceAll(
            RegExp(r'\s*(?:rupees?|INR|Rs\.?)$', caseSensitive: false),
            '',
          )
          .replaceAll(',', '')
          .trim();
      return _VoiceField(match, value);
    }
  }

  const numberWords =
      r'(?:zero|one|two|three|four|five|six|seven|eight|nine|ten|'
      r'eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|'
      r'eighteen|nineteen|twenty|thirty|forty|fifty|sixty|seventy|'
      r'eighty|ninety|hundred|thousand|lakh|lakhs|and|point)';
  final wordCurrency = RegExp(
    '((?:$numberWords[ -]+)+)(?:rupees?|INR\\b|Rs\\.?)',
    caseSensitive: false,
  );
  final wordMatch = wordCurrency.firstMatch(transcript);
  if (wordMatch != null) {
    final value = _parseEnglishAmountWords(wordMatch.group(1)!);
    if (value != null) return _VoiceField(wordMatch, value);
  }

  final triggeredAmount = RegExp(
    '\\b(?:spent|paid|bought|purchased|for|amount(?: is)?|price(?: is)?)'
    '\\s+((?:\\d[\\d,]*(?:\\.\\d{1,2})?|$numberWords)'
    '(?:[ -]+(?:\\d[\\d,]*(?:\\.\\d{1,2})?|$numberWords))*)',
    caseSensitive: false,
  ).firstMatch(transcript);
  if (triggeredAmount == null) return null;
  final rawValue = triggeredAmount.group(1)!.replaceAll(',', '').trim();
  final numericValue = double.tryParse(rawValue);
  final value = numericValue == null
      ? _parseEnglishAmountWords(rawValue)
      : rawValue;
  return value == null ? null : _VoiceField(triggeredAmount, value);
}

String? _parseEnglishAmountWords(String phrase) {
  const units = {
    'zero': 0,
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'eleven': 11,
    'twelve': 12,
    'thirteen': 13,
    'fourteen': 14,
    'fifteen': 15,
    'sixteen': 16,
    'seventeen': 17,
    'eighteen': 18,
    'nineteen': 19,
    'twenty': 20,
    'thirty': 30,
    'forty': 40,
    'fifty': 50,
    'sixty': 60,
    'seventy': 70,
    'eighty': 80,
    'ninety': 90,
  };
  final words = phrase.toLowerCase().split(RegExp(r'[\s-]+'));
  final point = words.indexOf('point');
  final wholeWords = point < 0 ? words : words.take(point).toList();
  final decimalWords = point < 0
      ? const <String>[]
      : words.skip(point + 1).toList();
  var total = 0;
  var group = 0;
  for (final word in wholeWords) {
    if (word == 'and') continue;
    final unit = units[word];
    if (unit != null) {
      group += unit;
    } else if (word == 'hundred') {
      group = (group == 0 ? 1 : group) * 100;
    } else {
      final scale = switch (word) {
        'thousand' => 1000,
        'lakh' || 'lakhs' => 100000,
        _ => null,
      };
      if (scale == null) return null;
      total += (group == 0 ? 1 : group) * scale;
      group = 0;
    }
  }
  var amount = total + group;
  if (decimalWords.isNotEmpty) {
    final decimals = decimalWords.map((word) => units[word]).toList();
    if (decimals.any((digit) => digit == null || digit > 9)) return null;
    return '$amount.${decimals.join()}';
  }
  return '$amount';
}

class ReceiptTransactionDraft {
  const ReceiptTransactionDraft({
    required this.description,
    required this.recognizedText,
    this.amount,
    this.date,
  });

  final String description;
  final String recognizedText;
  final String? amount;
  final String? date;

  static ReceiptTransactionDraft parse(String recognizedText) {
    final dateMatch = RegExp(
      r'(?<!\d)(?:\d{4}[-/.]\d{1,2}[-/.]\d{1,2}|'
      r'\d{1,2}[-/.]\d{1,2}[-/.]\d{4})(?!\d)',
    ).firstMatch(recognizedText);
    final date = dateMatch == null ? null : _normalizeReceiptDate(dateMatch[0]!);
    final labeledAmount = RegExp(
      r'(?:grand\s+total|total|amount\s+paid|amount)\D{0,18}(?:₹|INR\s*|Rs\.?\s*)?([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    ).allMatches(recognizedText).lastOrNull;
    final currencyAmount = RegExp(
      r'(?:₹|INR\s*|Rs\.?\s*)([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    ).allMatches(recognizedText).lastOrNull;
    final amount = (labeledAmount ?? currencyAmount)
        ?.group(1)
        ?.replaceAll(',', '');
    final description = recognizedText
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .firstWhere(
          (line) =>
              line.isNotEmpty &&
              line.length <= 100 &&
              !RegExp(
                r'^(?:grand\s+)?total\b|^(?:invoice|receipt|tax|gst|cgst|sgst)\b|^\d',
                caseSensitive: false,
              ).hasMatch(line),
          orElse: () => '',
        );
    return ReceiptTransactionDraft(
      description: description,
      recognizedText: recognizedText,
      amount: amount,
      date: date,
    );
  }

  static String? _normalizeReceiptDate(String value) {
    final parts = value.split(RegExp(r'[-/.]'));
    if (parts.length != 3) return null;
    final numbers = parts.map(int.tryParse).toList();
    if (numbers.any((part) => part == null)) return null;
    final yearFirst = parts.first.length == 4;
    final year = numbers[yearFirst ? 0 : 2]!;
    final month = numbers[1]!;
    final day = numbers[yearFirst ? 2 : 0]!;
    if (year < 1 || month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    final parsed = DateTime(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      return null;
    }
    return '${year.toString().padLeft(4, '0')}-'
        '${month.toString().padLeft(2, '0')}-'
        '${day.toString().padLeft(2, '0')}';
  }
}
