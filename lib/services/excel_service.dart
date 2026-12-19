import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../models/entry_model.dart';

class ExcelService {
  static const _dateFormat = 'dd/MM/yyyy HH:mm';

  /// تصدير القيود إلى ملف Excel
  static Future<Uint8List?> exportEntries({
    required List<EntryModel> entries,
    String? sheetTitle,
  }) async {
    try {
      final excel = Excel.createExcel();
      final sheetName = sheetTitle ?? 'القيود';

      final defaultSheet = excel.getDefaultSheet();
      if (defaultSheet != null) {
        excel.rename(defaultSheet, sheetName);
      }

      final sheet = excel[sheetName];

      // رأس الجدول
      final headers = [
        'رقم',
        'التاريخ',
        'اسم العميل',
        'الصنف',
        'الكمية',
        'نوع الدفع',
        'الاتجاه',
        'المبلغ',
        'الملاحظة',
        'تاريخ الإنشاء',
      ];

      final headerStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.fromHexString('#1565C0'),
        fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
        textWrapping: TextWrapping.WrapText,
      );

      for (int i = 0; i < headers.length; i++) {
        final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0),
        );
        cell.value = TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }

      // ضبط عرض الأعمدة
      sheet.setColumnWidth(0, 6); // رقم
      sheet.setColumnWidth(1, 18); // التاريخ
      sheet.setColumnWidth(2, 20); // اسم العميل
      sheet.setColumnWidth(3, 18); // الصنف
      sheet.setColumnWidth(4, 10); // الكمية
      sheet.setColumnWidth(5, 16); // نوع الدفع
      sheet.setColumnWidth(6, 12); // الاتجاه
      sheet.setColumnWidth(7, 14); // المبلغ
      sheet.setColumnWidth(8, 28); // الملاحظة
      sheet.setColumnWidth(9, 18); // تاريخ الإنشاء

      final dateFormatter = DateFormat(_dateFormat, 'en_US');
      final sortedEntries = List<EntryModel>.from(entries)
        ..sort((a, b) => b.date.compareTo(a.date));

      final creditStyle = CellStyle(
        fontColorHex: ExcelColor.fromHexString('#2E7D32'),
        horizontalAlign: HorizontalAlign.Center,
      );
      final debitStyle = CellStyle(
        fontColorHex: ExcelColor.fromHexString('#C62828'),
        horizontalAlign: HorizontalAlign.Center,
      );
      final evenRowStyle = CellStyle(
        backgroundColorHex: ExcelColor.fromHexString('#F3F4F6'),
      );

      for (int i = 0; i < sortedEntries.length; i++) {
        final entry = sortedEntries[i];
        final rowIndex = i + 1;
        final isCredit = entry.isCredit;
        final isEvenRow = i % 2 == 1;

        // 0: رقم
        final numCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex),
        );
        numCell.value = IntCellValue(i + 1);
        if (isEvenRow) numCell.cellStyle = evenRowStyle;

        // 1: التاريخ
        final dateCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex),
        );
        dateCell.value = TextCellValue(dateFormatter.format(entry.date));
        if (isEvenRow) dateCell.cellStyle = evenRowStyle;

        // 2: اسم العميل
        final customerCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex),
        );
        customerCell.value = TextCellValue(
          entry.customerName.isEmpty ? '-' : entry.customerName,
        );
        if (isEvenRow) customerCell.cellStyle = evenRowStyle;

        // 3: الصنف
        final itemCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIndex),
        );
        itemCell.value = TextCellValue(
          entry.itemName.isEmpty ? '-' : entry.itemName,
        );
        if (isEvenRow) itemCell.cellStyle = evenRowStyle;

        // 4: الكمية
        final qtyCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: rowIndex),
        );
        qtyCell.value = IntCellValue(entry.quantity > 0 ? entry.quantity : 1);
        if (isEvenRow) qtyCell.cellStyle = evenRowStyle;

        // 5: نوع الدفع
        final paymentCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: rowIndex),
        );
        paymentCell.value = TextCellValue(
          entry.paymentType.isEmpty ? '-' : entry.paymentType,
        );
        if (isEvenRow) paymentCell.cellStyle = evenRowStyle;

        // 6: الاتجاه (دخل / خرج)
        final dirCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: rowIndex),
        );
        dirCell.value = TextCellValue(isCredit ? 'دخل' : 'خرج');
        dirCell.cellStyle = isCredit ? creditStyle : debitStyle;

        // 7: المبلغ
        final amountCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: rowIndex),
        );
        amountCell.value = IntCellValue(entry.amount);
        amountCell.cellStyle = CellStyle(
          fontColorHex: isCredit
              ? ExcelColor.fromHexString('#2E7D32')
              : ExcelColor.fromHexString('#C62828'),
          horizontalAlign: HorizontalAlign.Center,
          backgroundColorHex: isEvenRow
              ? ExcelColor.fromHexString('#F3F4F6')
              : ExcelColor.fromHexString('#FFFFFF'),
        );

        // 8: الملاحظة
        final noteCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: rowIndex),
        );
        noteCell.value = TextCellValue(entry.note.isEmpty ? '-' : entry.note);
        if (isEvenRow) noteCell.cellStyle = evenRowStyle;

        // 9: تاريخ الإنشاء
        final createdCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: rowIndex),
        );
        createdCell.value = TextCellValue(dateFormatter.format(entry.createdAt));
        if (isEvenRow) createdCell.cellStyle = evenRowStyle;
      }

      // صف الإجمالي
      if (sortedEntries.isNotEmpty) {
        final totalRow = sortedEntries.length + 1;
        double totalCredit = 0;
        double totalDebit = 0;
        for (final e in sortedEntries) {
          if (e.isCredit) {
            totalCredit += e.amount;
          } else {
            totalDebit += e.amount;
          }
        }

        final totalStyle = CellStyle(
          bold: true,
          backgroundColorHex: ExcelColor.fromHexString('#E3F2FD'),
        );

        final totalLabelCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: totalRow),
        );
        totalLabelCell.value = TextCellValue('الإجمالي');
        totalLabelCell.cellStyle = totalStyle;

        final totalCreditCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: totalRow),
        );
        totalCreditCell.value = TextCellValue('دخل: ${totalCredit.toInt()}');
        totalCreditCell.cellStyle = CellStyle(
          bold: true,
          fontColorHex: ExcelColor.fromHexString('#2E7D32'),
          backgroundColorHex: ExcelColor.fromHexString('#E8F5E9'),
        );

        final totalDebitCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: totalRow),
        );
        totalDebitCell.value = TextCellValue('خرج: ${totalDebit.toInt()}');
        totalDebitCell.cellStyle = CellStyle(
          bold: true,
          fontColorHex: ExcelColor.fromHexString('#C62828'),
          backgroundColorHex: ExcelColor.fromHexString('#FFEBEE'),
        );

        final balanceCell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: totalRow),
        );
        final balance = totalCredit - totalDebit;
        balanceCell.value = TextCellValue(
          'الرصيد: ${balance >= 0 ? '+' : ''}${balance.toInt()}',
        );
        balanceCell.cellStyle = CellStyle(
          bold: true,
          fontColorHex: balance >= 0
              ? ExcelColor.fromHexString('#2E7D32')
              : ExcelColor.fromHexString('#C62828'),
          backgroundColorHex: ExcelColor.fromHexString('#E3F2FD'),
        );
      }

      final bytes = excel.encode();
      if (bytes == null) return null;
      return Uint8List.fromList(bytes);
    } catch (e) {
      if (kDebugMode) debugPrint('Excel export error: $e');
      return null;
    }
  }

  /// استيراد القيود من ملف Excel (يدعم التنسيق الجديد والقديم)
  static Future<ExcelImportResult> importEntries(Uint8List fileBytes) async {
    final errors = <String>[];
    final entries = <EntryModel>[];

    try {
      final excel = Excel.decodeBytes(fileBytes);

      if (excel.tables.isEmpty) {
        return ExcelImportResult(
          entries: [],
          errors: ['لم يتم العثور على بيانات في الملف'],
          successCount: 0,
        );
      }

      final sheetName = excel.tables.keys.first;
      final sheet = excel.tables[sheetName]!;

      if (sheet.rows.isEmpty) {
        return ExcelImportResult(
          entries: [],
          errors: ['الملف فارغ'],
          successCount: 0,
        );
      }

      final headerRow = sheet.rows.first;
      final headers = headerRow
          .map((cell) => cell?.value?.toString().trim() ?? '')
          .toList();

      final bool hasDate = headers.any((h) => h.contains('التاريخ'));
      final bool hasAmount = headers.any((h) => h.contains('المبلغ'));

      if (!hasDate || !hasAmount) {
        return ExcelImportResult(
          entries: [],
          errors: [
            'تنسيق الملف غير صحيح. يجب أن يحتوي على أعمدة: التاريخ، المبلغ، الاتجاه'
          ],
          successCount: 0,
        );
      }

      // مؤشرات الأعمدة ديناميكياً لدعم الملفات الجديدة والقديمة
      int dateCol = headers
          .indexWhere((h) => h.contains('التاريخ') && !h.contains('الإنشاء'));
      int customerCol = headers.indexWhere((h) => h.contains('العميل'));
      int itemCol = headers.indexWhere((h) => h.contains('الصنف'));
      int qtyCol = headers.indexWhere((h) => h.contains('الكمية'));
      int paymentCol = headers.indexWhere((h) => h.contains('الدفع'));
      int directionCol = headers
          .indexWhere((h) => h.contains('الاتجاه') || h == 'النوع');
      int amountCol = headers.indexWhere((h) => h.contains('المبلغ'));
      int noteCol = headers.indexWhere((h) => h.contains('الملاحظة'));

      if (dateCol == -1) dateCol = 1;
      if (customerCol == -1) customerCol = 2;
      if (directionCol == -1) directionCol = 3;
      if (amountCol == -1) amountCol = 4;
      if (noteCol == -1) noteCol = 5;

      final dateFormatter = DateFormat(_dateFormat, 'en_US');
      final shortDateFormatter = DateFormat('dd/MM/yyyy', 'en_US');

      for (int rowIndex = 1; rowIndex < sheet.rows.length; rowIndex++) {
        final row = sheet.rows[rowIndex];
        if (row.isEmpty) continue;

        try {
          final dateStr = _getCellValue(row, dateCol);
          final customerName = _getCellValue(row, customerCol);
          final itemName = itemCol >= 0 ? _getCellValue(row, itemCol) : '';
          final qtyStr = qtyCol >= 0 ? _getCellValue(row, qtyCol) : '1';
          final paymentType =
              paymentCol >= 0 ? _getCellValue(row, paymentCol) : '';
          final directionStr = _getCellValue(row, directionCol);
          final amountStr = _getCellValue(row, amountCol);
          final note = _getCellValue(row, noteCol);

          if (dateStr.isEmpty && customerName.isEmpty) continue;
          if (amountStr.isEmpty) continue;
          if (dateStr == 'الإجمالي' || customerName == 'الإجمالي') continue;

          DateTime? date;
          try {
            date = dateFormatter.parse(dateStr);
          } catch (_) {
            try {
              date = shortDateFormatter.parse(dateStr);
            } catch (_) {
              date = DateTime.tryParse(dateStr);
            }
          }

          if (date == null) {
            errors.add('السطر ${rowIndex + 1}: تاريخ غير صالح "$dateStr"');
            continue;
          }

          final amountClean =
              amountStr.replaceAll(',', '').replaceAll(' ', '');
          final amount = int.tryParse(amountClean) ??
              double.tryParse(amountClean)?.toInt();
          if (amount == null || amount <= 0) {
            errors.add('السطر ${rowIndex + 1}: مبلغ غير صالح "$amountStr"');
            continue;
          }

          final parsedQty = int.tryParse(qtyStr.trim()) ??
              double.tryParse(qtyStr.trim())?.toInt() ??
              1;
          final quantity = parsedQty > 0 ? parsedQty : 1;

          // تحليل الاتجاه: يدعم دخل/خرج وكذلك لي/عليّا القديمة
          bool isCredit = true; // الافتراضي: دخل
          if (directionStr.isNotEmpty) {
            final dirLower = directionStr.toLowerCase();
            if (dirLower.contains('خرج') ||
                dirLower.contains('مصروف') ||
                dirLower.contains('عليّا') ||
                dirLower.contains('عليا') ||
                dirLower.contains('عليه') ||
                dirLower.contains('أعطيته') ||
                dirLower.contains('debit') ||
                dirLower.contains('expense') ||
                dirLower == 'false') {
              isCredit = false;
            }
          }

          entries.add(EntryModel(
            id: '',
            amount: amount,
            isCredit: isCredit,
            date: date,
            note: note == '-' ? '' : note,
            customerName: customerName == '-' ? '' : customerName,
            itemName: itemName == '-' ? '' : itemName,
            quantity: quantity,
            paymentType: paymentType == '-' ? '' : paymentType,
            syncStatus: 1,
          ));
        } catch (e) {
          errors.add('السطر ${rowIndex + 1}: خطأ في القراءة - $e');
        }
      }

      return ExcelImportResult(
        entries: entries,
        errors: errors,
        successCount: entries.length,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('Excel import error: $e');
      return ExcelImportResult(
        entries: [],
        errors: ['خطأ في قراءة الملف: $e'],
        successCount: 0,
      );
    }
  }

  static String _getCellValue(List<Data?> row, int colIndex) {
    if (colIndex < 0 || colIndex >= row.length) return '';
    final cell = row[colIndex];
    if (cell == null || cell.value == null) return '';
    return cell.value.toString().trim();
  }
}

class ExcelImportResult {
  final List<EntryModel> entries;
  final List<String> errors;
  final int successCount;

  ExcelImportResult({
    required this.entries,
    required this.errors,
    required this.successCount,
  });

  bool get hasErrors => errors.isNotEmpty;
  bool get isSuccess => successCount > 0;
}
