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

  static VoiceTransactionDraft parse(String transcript) {
    final dateMatch = RegExp(r'\b\d{4}-\d{2}-\d{2}\b').firstMatch(transcript);
    final amountMatch = RegExp(
      r'(?:₹|INR\s*|Rs\.?\s*)(\d+(?:\.\d{1,2})?)|(\b\d+\.\d{1,2}\b)',
      caseSensitive: false,
    ).firstMatch(transcript);
    final amount = amountMatch?.group(1) ?? amountMatch?.group(2);
    var description = transcript
        .replaceAll(dateMatch?.group(0) ?? '', ' ')
        .replaceAll(amountMatch?.group(0) ?? '', ' ')
        .replaceAll(
          RegExp(
            r'\b(spent|paid|purchase|expense|for|at|on|rupees?|inr)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (description.isEmpty) description = transcript.trim();
    return VoiceTransactionDraft(
      transcript: transcript,
      description: description,
      amount: amount,
      date: dateMatch?.group(0),
    );
  }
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
    final date = RegExp(r'\b\d{4}-\d{2}-\d{2}\b').firstMatch(recognizedText);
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
      date: date?.group(0),
    );
  }
}
