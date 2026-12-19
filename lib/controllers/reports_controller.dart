import 'package:get/get.dart';
import 'package:printing/printing.dart';
import '../models/entry_model.dart';
import '../services/pdf_service.dart';
import 'dialog_helper.dart';
import 'entries_controller.dart';

enum ReportType { detailed, all, customer, period, customerPeriod }

enum QuickPeriod { today, thisMonth, thisYear, custom }

class ReportsController extends GetxController {
  final Rx<ReportType> reportType = ReportType.all.obs;
  final Rx<QuickPeriod> quickPeriod = QuickPeriod.today.obs;
  final RxString selectedCustomer = ''.obs;
  final Rx<DateTime> fromDate = Rx<DateTime>(_startOfToday());
  final Rx<DateTime> toDate = Rx<DateTime>(_endOfToday());
  final RxBool isGenerating = false.obs;

  static DateTime _startOfToday() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static DateTime _endOfToday() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
  }

  void applyQuickPeriod(QuickPeriod period) {
    final now = DateTime.now();
    quickPeriod.value = period;

    switch (period) {
      case QuickPeriod.today:
        fromDate.value = DateTime(now.year, now.month, now.day);
        toDate.value = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
        break;
      case QuickPeriod.thisMonth:
        fromDate.value = DateTime(now.year, now.month, 1);
        toDate.value = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
        break;
      case QuickPeriod.thisYear:
        fromDate.value = DateTime(now.year, 1, 1);
        toDate.value = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
        break;
      case QuickPeriod.custom:
        break;
    }
  }

  void setCustomFromDate(DateTime date) {
    fromDate.value = DateTime(date.year, date.month, date.day);
    quickPeriod.value = QuickPeriod.custom;
  }

  void setCustomToDate(DateTime date) {
    toDate.value = DateTime(date.year, date.month, date.day, 23, 59, 59, 999);
    quickPeriod.value = QuickPeriod.custom;
  }

  bool get isPeriodFiltered =>
      reportType.value == ReportType.detailed ||
      reportType.value == ReportType.period ||
      reportType.value == ReportType.customerPeriod;

  List<String> get availableCustomers =>
      Get.find<EntriesController>().customerNames;

  List<EntryModel> get filteredEntries {
    final allEntries = Get.find<EntriesController>().entries;
    List<EntryModel> filtered = List.from(allEntries);

    // Filter by customer
    if ((reportType.value == ReportType.customer ||
            reportType.value == ReportType.customerPeriod) &&
        selectedCustomer.value.isNotEmpty) {
      filtered = filtered
          .where((e) => e.customerName == selectedCustomer.value)
          .toList();
    }

    // Filter by date (from 00:00:00 of fromDate to 23:59:59.999 of toDate)
    if (isPeriodFiltered) {
      final startOfDay = DateTime(
        fromDate.value.year,
        fromDate.value.month,
        fromDate.value.day,
      );
      final endOfDay = DateTime(
        toDate.value.year,
        toDate.value.month,
        toDate.value.day,
        23,
        59,
        59,
        999,
      );

      filtered = filtered
          .where((e) => !e.date.isBefore(startOfDay) && !e.date.isAfter(endOfDay))
          .toList();
    }

    filtered.sort((a, b) => b.date.compareTo(a.date));
    return filtered;
  }

  String get quickPeriodLabel => switch (quickPeriod.value) {
        QuickPeriod.today => 'هذا اليوم',
        QuickPeriod.thisMonth => 'هذا الشهر',
        QuickPeriod.thisYear => 'هذا العام',
        QuickPeriod.custom => 'فترة مخصصة',
      };

  String get reportTitle => switch (reportType.value) {
        ReportType.detailed => 'تقرير مفصل ($quickPeriodLabel)',
        ReportType.customer => 'عميل محدد',
        ReportType.period => 'فترة محددة ($quickPeriodLabel)',
        ReportType.customerPeriod => 'عميل + فترة ($quickPeriodLabel)',
        _ => 'كل القيود',
      };

  Future<void> generateAndPrintPdf() async {
    isGenerating.value = true;
    try {
      final entries = filteredEntries;
      if (entries.isEmpty) {
        showMsgDialog(
          message: 'لا توجد قيود مطابقة للفلتر المحدد',
          type: MsgType.warning,
        );
        isGenerating.value = false;
        return;
      }

      final isDetailed = reportType.value == ReportType.detailed;
      final pdfBytes = isDetailed
          ? await PdfService.generateDetailedReport(
              entries: entries,
              reportTitle: reportTitle,
              fromDate: fromDate.value,
              toDate: toDate.value,
            )
          : await PdfService.generateReport(
              entries: entries,
              reportTitle: reportTitle,
              customerName: (reportType.value == ReportType.customer ||
                          reportType.value == ReportType.customerPeriod) &&
                      selectedCustomer.value.isNotEmpty
                  ? selectedCustomer.value
                  : null,
              fromDate: isPeriodFiltered ? fromDate.value : null,
              toDate: isPeriodFiltered ? toDate.value : null,
            );

      await Printing.layoutPdf(
        onLayout: (format) => pdfBytes,
        name: isDetailed ? 'تقرير_مفصل_حساباتي' : 'تقرير_حساباتي',
      );
    } catch (e) {
      showMsgDialog(message: 'فشل توليد التقرير: $e', type: MsgType.error);
    }
    isGenerating.value = false;
  }

  void selectReportType(ReportType type) {
    reportType.value = type;
    if (type == ReportType.detailed ||
        type == ReportType.period ||
        type == ReportType.customerPeriod) {
      applyQuickPeriod(QuickPeriod.today);
    }
    if (type == ReportType.detailed ||
        type == ReportType.all ||
        type == ReportType.period) {
      selectedCustomer.value = '';
    }
  }

  void resetFilters() {
    reportType.value = ReportType.all;
    selectedCustomer.value = '';
    applyQuickPeriod(QuickPeriod.today);
  }
}
