import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

final _amountFormatter = NumberFormat('#,##0', 'en_US');

extension NumberFormatting on num {
  String get formatAmount => _amountFormatter.format(this);
}

/// يحول الأرقام العربية/الفارسية إلى إنجليزية ويزيل الفواصل لإرجاع الرقم الصحيح الصافي
String normalizeDigits(String input) {
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  const persianDigits = '۰۱۲۳۴۵۶۷۸۹';
  final buffer = StringBuffer();
  for (int i = 0; i < input.length; i++) {
    final ch = input[i];
    final arIdx = arabicDigits.indexOf(ch);
    if (arIdx != -1) {
      buffer.write(arIdx);
      continue;
    }
    final faIdx = persianDigits.indexOf(ch);
    if (faIdx != -1) {
      buffer.write(faIdx);
      continue;
    }
    buffer.write(ch);
  }
  return buffer.toString();
}

int? parseFormattedInt(String? raw) {
  if (raw == null) return null;
  final digitsOnly =
      normalizeDigits(raw).replaceAll(RegExp(r'[^0-9]'), '');
  if (digitsOnly.isEmpty) return null;
  return int.tryParse(digitsOnly);
}

/// منسّق حقل إدخال يعرض فواصل الآلاف أثناء الكتابة فقط دون التأثير على القيمة الرقمية
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final normalizedNew = normalizeDigits(newValue.text);
    final digitsOnly = normalizedNew.replaceAll(RegExp(r'[^0-9]'), '');

    if (digitsOnly.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // حساب عدد الأرقام قبل موضع المؤشر الحالي للحفاظ على مكان المؤشر بدقة
    final selectionEnd =
        newValue.selection.end.clamp(0, normalizedNew.length);
    final digitsBeforeCursor = normalizedNew
        .substring(0, selectionEnd)
        .replaceAll(RegExp(r'[^0-9]'), '')
        .length;

    final parsed = int.tryParse(digitsOnly);
    if (parsed == null) return oldValue;

    final formatted = _amountFormatter.format(parsed);

    int newCursorOffset = 0;
    int seenDigits = 0;
    for (int i = 0; i < formatted.length; i++) {
      if (seenDigits >= digitsBeforeCursor) break;
      newCursorOffset = i + 1;
      if (formatted.codeUnitAt(i) >= 48 && formatted.codeUnitAt(i) <= 57) {
        seenDigits++;
      }
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: newCursorOffset.clamp(0, formatted.length),
      ),
    );
  }
}
