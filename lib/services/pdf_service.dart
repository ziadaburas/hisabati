import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart';
import '../models/entry_model.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

class PaymentMethodGroup {
  final String label;
  final bool isUnspecified;
  final List<EntryModel> entries;

  PaymentMethodGroup({
    required this.label,
    required this.isUnspecified,
    required this.entries,
  });

  double get total => entries.fold(0.0, (sum, e) => sum + e.amount);
}

class DetailedReportData {
  final List<PaymentMethodGroup> incomeGroups;
  final List<EntryModel> expenseEntries;

  DetailedReportData({
    required this.incomeGroups,
    required this.expenseEntries,
  });

  int get totalIncomeCount =>
      incomeGroups.fold(0, (sum, group) => sum + group.entries.length);

  double get totalIncome =>
      incomeGroups.fold(0.0, (sum, group) => sum + group.total);

  double get totalExpenses =>
      expenseEntries.fold(0.0, (sum, e) => sum + e.amount);

  double get netBalance => totalIncome - totalExpenses;

  int get totalCount => totalIncomeCount + expenseEntries.length;
}

class PdfService {
  static const String unspecifiedPaymentLabel = 'غير محدد';

  /// تنظيف النص من الأحرف المخفية التي تسبب خطأ في PDF
  static String cleanText(String text) {
    return text
        .replaceAll('\u202A', '')
        .replaceAll('\u202B', '')
        .replaceAll('\u202C', '')
        .replaceAll('\u202D', '')
        .replaceAll('\u202E', '')
        .replaceAll('\u200E', '')
        .replaceAll('\u200F', '');
  }

  /// تجميع القيود ديناميكياً حسب طرق الدفع الفعلية للداخل ثم جميع قيود الخرج
  static DetailedReportData groupEntriesForDetailedReport(
    List<EntryModel> entries,
  ) {
    final Map<String, PaymentMethodGroup> groupsMap = {};
    final List<EntryModel> expenseEntries = [];

    for (final entry in entries) {
      if (entry.isCredit) {
        final normalized = cleanText(entry.paymentType).trim();
        final isUnspecified = normalized.isEmpty;
        final key = isUnspecified ? '' : normalized.toLowerCase();
        final label = isUnspecified ? unspecifiedPaymentLabel : normalized;

        final group = groupsMap.putIfAbsent(
          key,
          () => PaymentMethodGroup(
            label: label,
            isUnspecified: isUnspecified,
            entries: [],
          ),
        );
        group.entries.add(entry);
      } else {
        expenseEntries.add(entry);
      }
    }

    final sortedGroups = groupsMap.values.toList()
      ..sort((a, b) {
        if (a.isUnspecified != b.isUnspecified) {
          return a.isUnspecified ? 1 : -1;
        }
        final totalCompare = b.total.compareTo(a.total);
        if (totalCompare != 0) return totalCompare;
        return a.label.compareTo(b.label);
      });

    return DetailedReportData(
      incomeGroups: sortedGroups,
      expenseEntries: expenseEntries,
    );
  }

  static Future<({pw.Font ttf, pw.Font ttfBold, pw.MemoryImage pdfImage})>
      _loadResources() async {
    final fontData = await rootBundle.load("assets/myfont.ttf");
    final fontDataBold = await rootBundle.load("assets/myfont.ttf");

    final ttf = pw.Font.ttf(fontData);
    final ttfBold = pw.Font.ttf(fontDataBold);
    final ByteData imageBytes =
        await rootBundle.load('assets/hisabati_logo_light.png');
    final Uint8List imageData = imageBytes.buffer.asUint8List();

    final Uint8List compressedImageData =
        await FlutterImageCompress.compressWithList(
      imageData,
      minWidth: 500,
      minHeight: 500,
      quality: 70,
      format: CompressFormat.jpeg,
    );

    final pw.MemoryImage pdfImage = pw.MemoryImage(compressedImageData);
    return (ttf: ttf, ttfBold: ttfBold, pdfImage: pdfImage);
  }

  static Future<Uint8List> generateDetailedReport({
    required List<EntryModel> entries,
    required String reportTitle,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    final pdf = pw.Document();
    final resources = await _loadResources();
    final ttf = resources.ttf;
    final ttfBold = resources.ttfBold;
    final pdfImage = resources.pdfImage;

    final dateFormatter = DateFormat('dd/MM/yyyy HH:mm');
    final amountFormatter = NumberFormat('#,##0');
    final data = groupEntriesForDetailedReport(entries);

    final List<pw.Widget> content = [];

    // أقسام الدخل مجمعة تلقائياً لكل طريقة دفع مستخدمة من قِبل المستخدم
    for (final group in data.incomeGroups) {
      content.add(
        _buildSectionBanner(
          title: 'عمليات الدفع: ${group.label}',
          countText: '${group.entries.length} عملية',
          color: PdfColors.blue800,
          ttf: ttf,
          ttfBold: ttfBold,
        ),
      );
      content.add(
        _buildIncomeGroupTable(
          entries: group.entries,
          dateFormatter: dateFormatter,
          amountFormatter: amountFormatter,
          ttf: ttf,
          ttfBold: ttfBold,
        ),
      );
      content.add(
        _buildSubtotalBar(
          label: 'إجمالي ${group.label} (${group.entries.length} عملية)',
          amountText: '+${amountFormatter.format(group.total)}',
          borderColor: PdfColors.blue800,
          bgColor: PdfColors.blue50,
          amountColor: PdfColors.green800,
          ttfBold: ttfBold,
        ),
      );
      content.add(pw.SizedBox(height: 16));
    }

    // قسم جميع عمليات الخرج
    if (data.expenseEntries.isNotEmpty) {
      content.add(
        _buildSectionBanner(
          title: 'عمليات الخرج',
          countText: '${data.expenseEntries.length} عملية',
          color: PdfColors.red800,
          ttf: ttf,
          ttfBold: ttfBold,
        ),
      );
      content.add(
        _buildExpensesTable(
          entries: data.expenseEntries,
          dateFormatter: dateFormatter,
          amountFormatter: amountFormatter,
          ttf: ttf,
          ttfBold: ttfBold,
        ),
      );
      content.add(
        _buildSubtotalBar(
          label: 'إجمالي الخرج (${data.expenseEntries.length} عملية)',
          amountText: '-${amountFormatter.format(data.totalExpenses)}',
          borderColor: PdfColors.red800,
          bgColor: PdfColors.red50,
          amountColor: PdfColors.red800,
          ttfBold: ttfBold,
        ),
      );
      content.add(pw.SizedBox(height: 18));
    }

    // الملخص النهائي والصافي
    content.add(
      _buildDetailedNetSummary(
        data: data,
        amountFormatter: amountFormatter,
        ttf: ttf,
        ttfBold: ttfBold,
      ),
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(
          base: ttf,
          bold: ttfBold,
        ),
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildHeader(
          reportTitle,
          null,
          fromDate,
          toDate,
          dateFormatter,
          pdfImage,
        ),
        footer: (context) => _buildFooter(context),
        build: (context) => content,
      ),
    );

    return pdf.save();
  }

  static Future<Uint8List> generateReport({
    required List<EntryModel> entries,
    required String reportTitle,
    String? customerName,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {

    final pdf = pw.Document();
    final resources = await _loadResources();
    final ttf = resources.ttf;
    final ttfBold = resources.ttfBold;
    final pdfImage = resources.pdfImage;
    // التاريخ مع الوقت
    final dateFormatter = DateFormat('dd/MM/yyyy HH:mm');
    final amountFormatter = NumberFormat('#,##0');

    double totalCredit = 0;
    double totalDebit = 0;

    for (final e in entries) {
      if (e.isCredit) {
        totalCredit += e.amount;
      } else {
        totalDebit += e.amount;
      }
    }

    final balance = totalCredit - totalDebit;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(
          base: ttf,
          bold: ttfBold,
        ),
        margin: const pw.EdgeInsets.all(32),

        header: (context) => _buildHeader(
          reportTitle,
          customerName,
          fromDate,
          toDate,
          dateFormatter,
          pdfImage
        ),

        footer: (context) => _buildFooter(context),

        build: (context) => [

          /// صندوق الملخص
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            margin: const pw.EdgeInsets.only(bottom: 20),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(8),
              color: PdfColors.grey100,
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [

                _buildSummaryColumn(
                  'إجمالي الدخل',
                  amountFormatter.format(totalCredit),
                  PdfColors.green800,
                ),

                pw.Container(width: 1, height: 40, color: PdfColors.grey400),

                _buildSummaryColumn(
                  'إجمالي الخرج',
                  amountFormatter.format(totalDebit),
                  PdfColors.red800,
                ),

                pw.Container(width: 1, height: 40, color: PdfColors.grey400),

                _buildSummaryColumn(
                  'الرصيد',
                  '${balance >= 0 ? "+" : ""}${amountFormatter.format(balance)}',
                  balance >= 0 ? PdfColors.green800 : PdfColors.red800,
                ),
              ],
            ),
          ),

          /// الجدول مع تلوين الصفوف
          pw.Table(
  border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
  columnWidths: {
    0: const pw.FlexColumnWidth(1.6), // ملاحظة
    1: const pw.FlexColumnWidth(1.3), // نوع الدفع
    2: const pw.FlexColumnWidth(1.4), // المبلغ
    3: const pw.FlexColumnWidth(0.9), // النوع
    4: const pw.FlexColumnWidth(0.8), // الكمية
    5: const pw.FlexColumnWidth(1.5), // الصنف
    6: const pw.FlexColumnWidth(1.4), // العميل
    7: const pw.FlexColumnWidth(1.7), // التاريخ
    8: const pw.FixedColumnWidth(22), // #
  },
  children: [
    // رأس الجدول
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.blue800),
      children: [
        _buildHeaderCell('ملاحظة', ttfBold),
        _buildHeaderCell('نوع الدفع', ttfBold),
        _buildHeaderCell('المبلغ', ttfBold),
        _buildHeaderCell('النوع', ttfBold),
        _buildHeaderCell('الكمية', ttfBold),
        _buildHeaderCell('الصنف', ttfBold),
        _buildHeaderCell('العميل', ttfBold),
        _buildHeaderCell('التاريخ', ttfBold),
        _buildHeaderCell('#', ttfBold),
      ],
    ),
    // صفوف البيانات
    ...List.generate(entries.length, (i) {
      final e = entries[i];
      final isOdd = i % 2 == 0;
      final bgColor = isOdd ? PdfColors.grey100 : PdfColors.white;
      final typeColor = e.isCredit ? PdfColors.green800 : PdfColors.red800;
      final typeText = e.isCredit ? 'دخل' : 'خرج';
      final amountText = '${e.isCredit ? '+' : '-'}${amountFormatter.format(e.amount)}';

      return pw.TableRow(
        decoration: pw.BoxDecoration(color: bgColor),
        children: [
          _buildDataCell(e.note.isEmpty ? '-' : cleanText(e.note), ttf, PdfColors.grey700), // ملاحظة
          _buildDataCell(e.paymentType.isEmpty ? '-' : cleanText(e.paymentType), ttf, PdfColors.blue800), // نوع الدفع
          _buildDataCell(amountText, ttfBold, typeColor), // المبلغ
          _buildDataCell(typeText, ttfBold, typeColor), // النوع
          _buildDataCell('${e.quantity > 0 ? e.quantity : 1}', ttf, PdfColors.grey800), // الكمية
          _buildDataCell(e.itemName.isEmpty ? '-' : cleanText(e.itemName), ttf, PdfColors.grey800), // الصنف
          _buildDataCell(e.customerName.isEmpty ? '-' : cleanText(e.customerName), ttf, PdfColors.grey800), // العميل
          _buildDataCell(dateFormatter.format(e.date), ttf, PdfColors.grey800), // التاريخ
          _buildDataCell('${i + 1}', ttf, PdfColors.grey700), // #
        ],
      );
    }),
  ],
),

          pw.SizedBox(height: 20),

          /// صندوق الإجمالي
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.blue50,
              border: pw.Border.all(color: PdfColors.blue800),
              borderRadius: pw.BorderRadius.circular(4),
            ),

            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,

              children: [

                pw.Text(
                  'عدد العمليات: ${entries.length}',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 11,
                  ),
                ),

                pw.Text(
                  'صافي الرصيد: ${balance >= 0 ? "+" : ""}${amountFormatter.format(balance)}',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 11,
                    color: balance >= 0
                        ? PdfColors.green800
                        : PdfColors.red800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildHeaderCell(String text, pw.Font font) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          font: font,
          color: PdfColors.white,
          fontWeight: pw.FontWeight.bold,
          fontSize: 9,
        ),
      ),
    );
  }

  static pw.Widget _buildDataCell(String text, pw.Font font, PdfColor color) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          font: font,
          fontSize: 8,
          color: color,
        ),
      ),
    );
  }

  static pw.Widget _buildHeader(
    String title,
    String? customerName,
    DateTime? fromDate,
    DateTime? toDate,
    DateFormat dateFormatter,
    pw.ImageProvider pdfImage
  ) {

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 20),

      child: 
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,

            children: [
              pw.Text(
                'تطبيق\n حساباتي',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue800,
                ),
              ),
              pw.Image(pdfImage,
                width: 80, // يمكنك التحكم بالعرض
                height: 80, // يمكنك التحكم بالطول
                fit: pw.BoxFit.contain, // طريقة احتواء الصورة
              
              ),

      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
              pw.Text(
                'تاريخ التقرير: ${dateFormatter.format(DateTime.now())}',
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
              ),
              pw.Text(
                'نوع التقرير: $title',
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
              ),
          

          if (customerName != null)
            pw.Text(
              'العميل: ${cleanText(customerName)}',
              style: const pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey700,
              ),
            ),

          if (fromDate != null || toDate != null)
            pw.Text(
              _formatPeriodLabel(fromDate, toDate),
              style: const pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey700,
              ),
            ),
            ],
          ),

        //   pw.SizedBox(height: 8),


        //   pw.Divider(
        //     color: PdfColors.blue800,
        //     thickness: 2,
        //   ),
        ],
      ),
    );
  }

  static String _formatPeriodLabel(DateTime? fromDate, DateTime? toDate) {
    final dayFormatter = DateFormat('dd/MM/yyyy');
    if (fromDate != null && toDate != null) {
      final sameDay = fromDate.year == toDate.year &&
          fromDate.month == toDate.month &&
          fromDate.day == toDate.day;
      if (sameDay) {
        return 'الفترة: ${dayFormatter.format(fromDate)}';
      }
      return 'الفترة: من ${dayFormatter.format(fromDate)} إلى ${dayFormatter.format(toDate)}';
    }
    return 'الفترة: ${fromDate != null ? dayFormatter.format(fromDate) : "..."} - ${toDate != null ? dayFormatter.format(toDate) : "..."}';
  }

  static pw.Widget _buildFooter(pw.Context context) {

    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),

      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,

        children: [

          pw.Text(
            'تم الإنشاء بواسطة تطبيق حساباتي',
            style: const pw.TextStyle(
              fontSize: 8,
              color: PdfColors.grey600,
            ),
          ),

          pw.Text(
            'الصفحة ${context.pageNumber} / ${context.pagesCount}',
            style: const pw.TextStyle(
              fontSize: 8,
              color: PdfColors.grey600,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSectionBanner({
    required String title,
    required String countText,
    required PdfColor color,
    required pw.Font ttf,
    required pw.Font ttfBold,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: pw.BoxDecoration(
        color: color,
        borderRadius: const pw.BorderRadius.only(
          topLeft: pw.Radius.circular(6),
          topRight: pw.Radius.circular(6),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              font: ttfBold,
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
          pw.Text(
            countText,
            style: pw.TextStyle(
              font: ttf,
              fontSize: 9,
              color: PdfColors.white,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildIncomeGroupTable({
    required List<EntryModel> entries,
    required DateFormat dateFormatter,
    required NumberFormat amountFormatter,
    required pw.Font ttf,
    required pw.Font ttfBold,
  }) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: {
        0: const pw.FlexColumnWidth(1.9), // ملاحظة
        1: const pw.FlexColumnWidth(1.4), // المبلغ
        2: const pw.FlexColumnWidth(0.9), // الكمية
        3: const pw.FlexColumnWidth(1.6), // الصنف
        4: const pw.FlexColumnWidth(1.5), // العميل
        5: const pw.FlexColumnWidth(1.8), // التاريخ
        6: const pw.FixedColumnWidth(24), // #
      },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: PdfColors.blueGrey700),
          children: [
            _buildHeaderCell('ملاحظة', ttfBold),
            _buildHeaderCell('المبلغ', ttfBold),
            _buildHeaderCell('الكمية', ttfBold),
            _buildHeaderCell('الصنف', ttfBold),
            _buildHeaderCell('العميل', ttfBold),
            _buildHeaderCell('التاريخ', ttfBold),
            _buildHeaderCell('#', ttfBold),
          ],
        ),
        ...List.generate(entries.length, (i) {
          final e = entries[i];
          final bgColor = i % 2 == 0 ? PdfColors.grey100 : PdfColors.white;
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: bgColor),
            children: [
              _buildDataCell(
                e.note.isEmpty ? '-' : cleanText(e.note),
                ttf,
                PdfColors.grey700,
              ),
              _buildDataCell(
                '+${amountFormatter.format(e.amount)}',
                ttfBold,
                PdfColors.green800,
              ),
              _buildDataCell(
                '${e.quantity > 0 ? e.quantity : 1}',
                ttf,
                PdfColors.grey800,
              ),
              _buildDataCell(
                e.itemName.isEmpty ? '-' : cleanText(e.itemName),
                ttf,
                PdfColors.grey800,
              ),
              _buildDataCell(
                e.customerName.isEmpty ? '-' : cleanText(e.customerName),
                ttf,
                PdfColors.grey800,
              ),
              _buildDataCell(
                dateFormatter.format(e.date),
                ttf,
                PdfColors.grey800,
              ),
              _buildDataCell('${i + 1}', ttf, PdfColors.grey700),
            ],
          );
        }),
      ],
    );
  }

  static pw.Widget _buildExpensesTable({
    required List<EntryModel> entries,
    required DateFormat dateFormatter,
    required NumberFormat amountFormatter,
    required pw.Font ttf,
    required pw.Font ttfBold,
  }) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: {
        0: const pw.FlexColumnWidth(1.6), // ملاحظة
        1: const pw.FlexColumnWidth(1.3), // نوع الدفع
        2: const pw.FlexColumnWidth(1.4), // المبلغ
        3: const pw.FlexColumnWidth(0.8), // الكمية
        4: const pw.FlexColumnWidth(1.5), // الصنف
        5: const pw.FlexColumnWidth(1.4), // العميل
        6: const pw.FlexColumnWidth(1.7), // التاريخ
        7: const pw.FixedColumnWidth(22), // #
      },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: PdfColors.red700),
          children: [
            _buildHeaderCell('ملاحظة', ttfBold),
            _buildHeaderCell('نوع الدفع', ttfBold),
            _buildHeaderCell('المبلغ', ttfBold),
            _buildHeaderCell('الكمية', ttfBold),
            _buildHeaderCell('الصنف', ttfBold),
            _buildHeaderCell('العميل', ttfBold),
            _buildHeaderCell('التاريخ', ttfBold),
            _buildHeaderCell('#', ttfBold),
          ],
        ),
        ...List.generate(entries.length, (i) {
          final e = entries[i];
          final bgColor = i % 2 == 0 ? PdfColors.grey100 : PdfColors.white;
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: bgColor),
            children: [
              _buildDataCell(
                e.note.isEmpty ? '-' : cleanText(e.note),
                ttf,
                PdfColors.grey700,
              ),
              _buildDataCell(
                e.paymentType.isEmpty ? '-' : cleanText(e.paymentType),
                ttf,
                PdfColors.blue800,
              ),
              _buildDataCell(
                '-${amountFormatter.format(e.amount)}',
                ttfBold,
                PdfColors.red800,
              ),
              _buildDataCell(
                '${e.quantity > 0 ? e.quantity : 1}',
                ttf,
                PdfColors.grey800,
              ),
              _buildDataCell(
                e.itemName.isEmpty ? '-' : cleanText(e.itemName),
                ttf,
                PdfColors.grey800,
              ),
              _buildDataCell(
                e.customerName.isEmpty ? '-' : cleanText(e.customerName),
                ttf,
                PdfColors.grey800,
              ),
              _buildDataCell(
                dateFormatter.format(e.date),
                ttf,
                PdfColors.grey800,
              ),
              _buildDataCell('${i + 1}', ttf, PdfColors.grey700),
            ],
          );
        }),
      ],
    );
  }

  static pw.Widget _buildSubtotalBar({
    required String label,
    required String amountText,
    required PdfColor borderColor,
    required PdfColor bgColor,
    required PdfColor amountColor,
    required pw.Font ttfBold,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: pw.BoxDecoration(
        color: bgColor,
        border: pw.Border.all(color: borderColor, width: 0.8),
        borderRadius: const pw.BorderRadius.only(
          bottomLeft: pw.Radius.circular(6),
          bottomRight: pw.Radius.circular(6),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              font: ttfBold,
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey900,
            ),
          ),
          pw.Text(
            amountText,
            style: pw.TextStyle(
              font: ttfBold,
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: amountColor,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildDetailedNetSummary({
    required DetailedReportData data,
    required NumberFormat amountFormatter,
    required pw.Font ttf,
    required pw.Font ttfBold,
  }) {
    final isPositive = data.netBalance >= 0;
    final netColor = isPositive ? PdfColors.green800 : PdfColors.red800;

    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.blue800, width: 1.2),
        borderRadius: pw.BorderRadius.circular(6),
        color: PdfColors.grey50,
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const pw.BoxDecoration(
              color: PdfColors.blue800,
              borderRadius: pw.BorderRadius.only(
                topLeft: pw.Radius.circular(5),
                topRight: pw.Radius.circular(5),
              ),
            ),
            child: pw.Text(
              'الملخص النهائي والصافي',
              style: pw.TextStyle(
                font: ttfBold,
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: pw.Column(
              children: [
                ...data.incomeGroups.map(
                  (group) => _buildSummaryRow(
                    'إجمالي ${group.label} (${group.entries.length} عملية)',
                    '+${amountFormatter.format(group.total)}',
                    ttf,
                    PdfColors.grey800,
                    PdfColors.green800,
                  ),
                ),
                if (data.incomeGroups.isNotEmpty) ...[
                  pw.Divider(color: PdfColors.grey300, height: 12),
                ],
                _buildSummaryRow(
                  'إجمالي الدخل (${data.totalIncomeCount} عملية)',
                  '+${amountFormatter.format(data.totalIncome)}',
                  ttfBold,
                  PdfColors.grey900,
                  PdfColors.green800,
                ),
                pw.SizedBox(height: 4),
                _buildSummaryRow(
                  'إجمالي الخرج (${data.expenseEntries.length} عملية)',
                  '-${amountFormatter.format(data.totalExpenses)}',
                  ttfBold,
                  PdfColors.grey900,
                  PdfColors.red800,
                ),
              ],
            ),
          ),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: pw.BoxDecoration(
              color: isPositive ? PdfColors.green50 : PdfColors.red50,
              border: pw.Border(
                top: pw.BorderSide(color: netColor, width: 1),
              ),
              borderRadius: const pw.BorderRadius.only(
                bottomLeft: pw.Radius.circular(5),
                bottomRight: pw.Radius.circular(5),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'الصافي (${data.totalCount} عملية)',
                  style: pw.TextStyle(
                    font: ttfBold,
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: netColor,
                  ),
                ),
                pw.Text(
                  '${isPositive ? "+" : ""}${amountFormatter.format(data.netBalance)}',
                  style: pw.TextStyle(
                    font: ttfBold,
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: netColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSummaryRow(
    String label,
    String value,
    pw.Font font,
    PdfColor labelColor,
    PdfColor valueColor,
  ) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(font: font, fontSize: 10, color: labelColor),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(font: font, fontSize: 10, color: valueColor),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSummaryColumn(
      String label,
      String value,
      PdfColor color,
      ) {

    return pw.Column(
      children: [

        pw.Text(
          label,
          style: const pw.TextStyle(
            fontSize: 10,
            color: PdfColors.grey700,
          ),
        ),

        pw.SizedBox(height: 4),

        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
